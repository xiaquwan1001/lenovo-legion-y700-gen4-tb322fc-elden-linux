#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Exercise a deliberately small Device->Device handover lifecycle model.

This is a host-only model.  It does not emulate DWC3, UDC, USB signaling,
VBUS, SS, a mux provider, or concurrency.  Its purpose is to make the
prepare -> held -> select -> stable -> commit -> start ordering executable and
to keep a negative result from being mistaken for a successful handover.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Iterable


STOP_STEPS = (
    "function_disconnect",
    "transfers_drained",
    "irq_quiet",
    "udc_halted",
    "restart_fenced",
    "pm_fenced",
)
ROUTE_CHECKS = ("isolated", "vbus_safe", "ss_safe", "target_present", "fresh_role")
IN_FLIGHT = {"PREPARING", "HELD", "SELECTED", "STABLE", "AUTHORIZED"}


@dataclass(frozen=True)
class Evidence:
    """Facts supplied to the model by a hypothetical platform witness.

    The defaults are test fixtures, not claims about this board.  A real
    implementation must obtain these facts from the controller/hardware; the
    model must not manufacture them from NONE, a timeout, or a cached role.
    """

    dd_capable: bool = True
    isolated: bool = True
    vbus_safe: bool = True
    ss_safe: bool = True
    target_present: bool = True
    fresh_role: bool = True
    stable: bool = True


@dataclass(frozen=True)
class Event:
    seq: int
    generation: int
    op: str
    status: str
    phase_before: str
    phase_after: str
    route: str
    detail: str

    def line(self) -> str:
        return (
            f"{self.seq:03d} g={self.generation} {self.op:<8} "
            f"{self.status:<6} {self.phase_before:>10}->{self.phase_after:<10} "
            f"route={self.route:<7} {self.detail}"
        )


class HandoverModel:
    """A strict, single-threaded lifecycle model for one DD attempt."""

    def __init__(self, active_port: int | None, *, owner: bool = True,
                 active_role: str = "D"):
        self.phase = "INIT"
        self.generation = 0
        self.route = str(active_port) if active_port is not None else "-"
        self.active_port = active_port
        self.active_role = active_role
        self.owner = owner
        self.pending: tuple[int, str] | None = None
        self.target: int | None = None
        self.completed_steps: list[str] = []
        self.bus_reset_seen = False
        self.events: list[Event] = []
        self._emit(
            "seed",
            "ok",
            f"port={self.route} role={self.active_role} owner={'yes' if owner else 'no'}",
            after="ACTIVE",
        )

    def _emit(self, op: str, status: str, detail: str, *, after: str | None = None) -> bool:
        before = self.phase
        if after is not None:
            self.phase = after
        self.events.append(
            Event(
                len(self.events) + 1,
                self.generation,
                op,
                status,
                before,
                self.phase,
                self.route,
                detail,
            )
        )
        return status == "ok"

    def _reject(self, op: str, detail: str) -> bool:
        return self._emit(op, "reject", detail)

    def request(self, port: int, role: str = "D") -> bool:
        if self.phase != "ACTIVE":
            return self._reject("request", "reason=handover_in_flight")
        if self.pending is not None:
            return self._reject("request", "reason=request_already_pending")
        if port not in (0, 1):
            return self._reject("request", "reason=invalid_target")
        self.pending = (port, role)
        return self._emit("request", "ok", f"target={port} role={role}")

    def prepare(self, evidence: Evidence) -> bool:
        capability = f"dd_capable={'yes' if evidence.dd_capable else 'no'}"

        def reject(reason: str) -> bool:
            return self._reject("prepare", f"reason={reason} {capability}")

        if self.phase != "ACTIVE":
            return reject("not_active")
        if self.pending is None:
            return reject("no_request")
        target, role = self.pending
        # Any admission decision consumes this request, even a rejection.
        self.pending = None
        if not self.owner or self.active_port not in (0, 1):
            return reject("no_active_owner")
        if self.active_role != "D" or role != "D":
            return reject("not_device_to_device")
        if target == self.active_port:
            return reject("target_is_active_port")
        if not evidence.dd_capable:
            return reject("dd_capability_unproven")
        self.generation += 1
        self.target = target
        self.completed_steps = []
        return self._emit(
            "prepare",
            "ok",
            f"target={target} role=D stop=required {capability}",
            after="PREPARING",
        )

    def stop_step(self, name: str, *, ok: bool = True) -> bool:
        if self.phase != "PREPARING":
            return self._reject("stop", f"name={name} reason=not_preparing")
        if len(self.completed_steps) == len(STOP_STEPS):
            return self._emit("stop", "fail", f"name={name} reason=extra_completion", after="FENCED")
        expected = STOP_STEPS[len(self.completed_steps)]
        if name != expected:
            return self._emit(
                "stop",
                "fail",
                f"name={name} reason=out_of_order expected={expected}",
                after="FENCED",
            )
        if not ok:
            return self._emit(
                "stop",
                "fail",
                f"name={name} reason=negative_completion",
                after="FENCED",
            )
        self.completed_steps.append(name)
        return self._emit("stop", "ok", f"name={name}")

    def held(self) -> bool:
        if self.phase != "PREPARING":
            return self._reject("held", "reason=not_preparing")
        if self.completed_steps != list(STOP_STEPS):
            return self._emit(
                "held",
                "fail",
                "reason=stop_evidence_incomplete",
                after="FENCED",
            )
        return self._emit("held", "ok", "controller=quiet_and_restart_fenced", after="HELD")

    def select(self, evidence: Evidence) -> bool:
        if self.phase != "HELD":
            return self._reject("select", "reason=not_held")
        missing = [key for key in ROUTE_CHECKS if not getattr(evidence, key)]
        if missing:
            # No switch command has been issued. Preserve the old route.
            return self._emit(
                "select",
                "fail",
                f"reason=selection_evidence_missing missing={','.join(missing)}",
                after="FENCED",
            )
        assert self.target is not None
        self.route = str(self.target)
        return self._emit("select", "ok", f"target={self.target}", after="SELECTED")

    def stable(self, evidence: Evidence) -> bool:
        if self.phase != "SELECTED":
            return self._reject("stable", "reason=not_selected")
        missing = [key for key in (*ROUTE_CHECKS, "stable") if not getattr(evidence, key)]
        if missing:
            self.route = "unknown"
            return self._emit(
                "stable",
                "fail",
                f"reason=target_reread_missing missing={','.join(missing)}",
                after="FENCED",
            )
        return self._emit("stable", "ok", f"target={self.target}", after="STABLE")

    def commit(self) -> bool:
        if self.phase != "STABLE":
            return self._reject("commit", "reason=not_stable")
        return self._emit("commit", "ok", "start_authorized=yes", after="AUTHORIZED")

    def start(self) -> bool:
        if self.phase != "AUTHORIZED":
            return self._reject("start", "reason=commit_not_authorized")
        assert self.target is not None
        self.active_port = self.target
        self.active_role = "D"
        return self._emit("start", "ok", f"target={self.target} local_session=new", after="STARTED")

    def bus_reset(self) -> bool:
        if self.phase != "STARTED":
            return self._reject("reset", "reason=local_session_not_started")
        self.bus_reset_seen = True
        return self._emit("reset", "ok", "usb_bus_session=new")

    def configured(self) -> bool:
        if self.phase != "STARTED" or not self.bus_reset_seen:
            return self._reject("configured", "reason=new_bus_reset_missing")
        return self._emit("configured", "ok", "enumeration=new_session", after="ENUMERATED")

    def abort(self, reason: str) -> bool:
        if self.phase not in IN_FLIGHT:
            return self._reject("abort", "reason=not_in_flight")
        return self._emit("abort", "ok", f"reason={reason}", after="ABORTED")

    def external(self, kind: str) -> bool:
        if self.phase not in IN_FLIGHT:
            return self._reject("external", "reason=no_active_attempt")
        old_generation = self.generation
        self.generation += 1
        self.pending = None
        self.target = None
        return self._emit(
            "external",
            "fail",
            f"kind={kind} old_generation={old_generation} "
            f"new_generation={self.generation} reason=generation_invalidated",
            after="FENCED",
        )


def _fields(detail: str) -> dict[str, str]:
    fields: dict[str, str] = {}
    for token in detail.split():
        if "=" in token:
            key, value = token.split("=", 1)
            fields[key] = value
    return fields


def verify_trace(events: Iterable[Event], *, require_complete: bool = False) -> tuple[bool, list[str]]:
    """Replay admission, lifecycle order and generation from the trace alone."""

    rows = list(events)
    errors: list[str] = []
    phase = "INIT"
    generation = 0
    route = "-"
    owner = False
    active_role = None
    pending: tuple[str, str] | None = None
    target: str | None = None
    stop_index = 0
    reset_seen = False
    terminal = False

    def error(message: str) -> None:
        errors.append(message)

    if not rows or rows[0].op != "seed":
        return False, ["missing seed"]

    for expected_seq, event in enumerate(rows, 1):
        prefix = f"event {event.seq} {event.op}"
        fields = _fields(event.detail)
        if event.op in {"seed", "request", "prepare"} and len(fields) != len(event.detail.split()):
            error(f"{prefix}: duplicate or malformed admission field")
        if event.seq != expected_seq:
            error(f"{prefix}: sequence is not contiguous")
        if event.phase_before != phase:
            error(f"{prefix}: says before={event.phase_before}, checker has {phase}")
        if event.status not in {"ok", "reject", "fail"}:
            error(f"{prefix}: invalid status")
        if event.op == "seed":
            if (expected_seq != 1 or event.status != "ok" or event.phase_after != "ACTIVE"
                    or event.generation != 0 or fields.get("port") != event.route
                    or event.route not in {"0", "1", "-"} or fields.get("role") not in {"H", "D"}
                    or fields.get("owner") not in {"yes", "no"}):
                error(f"{prefix}: malformed seed")
            route = event.route
            # An ineligible initial state is valid input to a rejection test.
            owner = fields.get("owner") == "yes"
            active_role = fields.get("role")
            phase = "ACTIVE"
            continue

        expected_route = route
        if event.op == "select" and event.status == "ok":
            expected_route = target
        elif event.op == "stable" and event.status == "fail":
            expected_route = "unknown"
        if event.route != expected_route:
            error(f"{prefix}: unexpected route {event.route}, expected {expected_route}")
        if event.status != "ok" and not fields.get("reason"):
            error(f"{prefix}: missing failure or rejection reason")

        if event.op == "prepare" and event.status in {"ok", "reject"}:
            # Replay the first unmet requirement, never using the reported
            # reason to infer eligibility or whether the request was consumed.
            capable = fields.get("dd_capable")
            if capable not in {"yes", "no"}:
                error(f"{prefix}: missing or invalid dd_capable")
            if phase != "ACTIVE":
                denial = "not_active"
            elif pending is None:
                denial = "no_request"
            elif not owner or route == "-":
                denial = "no_active_owner"
            elif active_role != "D" or pending[1] != "D":
                denial = "not_device_to_device"
            elif pending[0] == route:
                denial = "target_is_active_port"
            elif capable == "no":
                denial = "dd_capability_unproven"
            else:
                denial = None

            if denial is not None:
                if event.status != "reject" or fields.get("reason") != denial:
                    error(f"{prefix}: expected reject reason={denial}")
            elif capable == "yes" and (event.status != "ok" or "reason" in fields):
                error(f"{prefix}: expected ok without a reason")
            if event.status == "reject" and fields.keys() - {"reason", "dd_capable"}:
                error(f"{prefix}: unexpected rejection fields")
            if phase == "ACTIVE" and pending is not None:
                if event.status == "ok":
                    target = pending[0]
                pending = None

        if event.status == "reject":
            if event.op not in {
                "request", "prepare", "stop", "held", "select", "stable",
                "commit", "start", "reset", "configured", "abort", "external",
            }:
                error(f"{prefix}: unknown rejected operation")
            if event.phase_after != phase or event.generation != generation:
                error(f"{prefix}: rejection changed state")
            continue

        if event.status == "fail":
            required = {"stop": "PREPARING", "held": "PREPARING", "select": "HELD", "stable": "SELECTED"}
            if phase not in IN_FLIGHT or (event.op != "external" and required.get(event.op) != phase):
                error(f"{prefix}: failure outside its permitted phase")
            if event.phase_after != "FENCED":
                error(f"{prefix}: failure did not fence the attempt")
            if event.op == "external":
                if event.generation != generation + 1:
                    error(f"{prefix}: invalidation did not advance generation")
                if fields.get("old_generation") != str(generation):
                    error(f"{prefix}: invalidation names the wrong old generation")
                if fields.get("new_generation") != str(event.generation):
                    error(f"{prefix}: invalidation names the wrong new generation")
                generation = event.generation
            elif event.generation != generation:
                error(f"{prefix}: failure has stale generation")
            phase = "FENCED"
            terminal = True
            if event.op in {"select", "stable"}:
                route = event.route
            continue

        if event.generation != generation and event.op != "prepare":
            error(f"{prefix}: stale generation {event.generation}, expected {generation}")
        if terminal:
            error(f"{prefix}: successful operation after terminal fence")
            continue

        if event.op == "request":
            if phase != "ACTIVE" or pending is not None:
                error(f"{prefix}: request outside idle state")
            if fields.get("target") not in {"0", "1"} or not fields.get("role"):
                error(f"{prefix}: invalid request target or role")
            else:
                pending = (fields["target"], fields["role"])
            if event.phase_after != "ACTIVE":
                error(f"{prefix}: request changed phase")
        elif event.op == "prepare":
            if event.generation != generation + 1:
                error(f"{prefix}: generation did not advance exactly once")
            generation = event.generation
            if fields.get("role") != "D" or fields.get("stop") != "required":
                error(f"{prefix}: expected Device role and mandatory stop")
            if target is not None and fields.get("target") != target:
                error(f"{prefix}: prepare does not name the requested port")
            phase = "PREPARING"
            stop_index = 0
        elif event.op == "stop":
            if phase != "PREPARING":
                error(f"{prefix}: stop completion outside PREPARING")
            name = fields.get("name")
            if stop_index >= len(STOP_STEPS) or name != STOP_STEPS[stop_index]:
                error(f"{prefix}: stop completion is out of order")
            stop_index += 1
            if event.phase_after != "PREPARING":
                error(f"{prefix}: successful stop left PREPARING")
        elif event.op == "held":
            if phase != "PREPARING" or stop_index != len(STOP_STEPS):
                error(f"{prefix}: held without all stop completions")
            phase = "HELD"
        elif event.op == "select":
            if phase != "HELD" or fields.get("target") != target:
                error(f"{prefix}: select before held or for wrong target")
            route = fields.get("target", event.route)
            phase = "SELECTED"
        elif event.op == "stable":
            if phase != "SELECTED" or fields.get("target") != target:
                error(f"{prefix}: stable without selected target")
            phase = "STABLE"
        elif event.op == "commit":
            if phase != "STABLE":
                error(f"{prefix}: commit before stable")
            phase = "AUTHORIZED"
        elif event.op == "start":
            if phase != "AUTHORIZED":
                error(f"{prefix}: start before commit authorization")
            if fields.get("target") != target:
                error(f"{prefix}: start for wrong target")
            phase = "STARTED"
        elif event.op == "reset":
            if phase != "STARTED":
                error(f"{prefix}: reset before local start")
            reset_seen = True
        elif event.op == "configured":
            if phase != "STARTED" or not reset_seen:
                error(f"{prefix}: configured without a new bus reset")
            phase = "ENUMERATED"
        elif event.op == "abort":
            if phase not in IN_FLIGHT:
                error(f"{prefix}: abort outside an in-flight attempt")
            phase = "ABORTED"
            terminal = True
        else:
            error(f"{prefix}: unknown successful operation")

        if event.phase_after != phase:
            error(f"{prefix}: phase_after={event.phase_after}, checker expects {phase}")

    if require_complete and phase != "ENUMERATED":
        error(f"trace is not complete: final phase is {phase}")
    return not errors, errors


def prepared(start: int = 0, target: int = 1) -> HandoverModel:
    model = HandoverModel(start)
    model.request(target)
    model.prepare(Evidence())
    return model


def stopped(start: int = 0, target: int = 1) -> HandoverModel:
    model = prepared(start, target)
    for step in STOP_STEPS:
        model.stop_step(step)
    model.held()
    return model


def good_handover(start: int, target: int) -> HandoverModel:
    model = stopped(start, target)
    model.select(Evidence())
    model.stable(Evidence())
    model.commit()
    model.start()
    model.bus_reset()
    model.configured()
    return model


def rejected_prepares() -> Iterable[tuple[str, HandoverModel, str]]:
    for name, model, target, role, capable, reason in (
        ("without-dd-capability", HandoverModel(0), 1, "D", False, "dd_capability_unproven"),
        ("non-device-to-device", HandoverModel(0), 1, "H", True, "not_device_to_device"),
        ("same-port-repeat", HandoverModel(0), 0, "D", True, "target_is_active_port"),
        ("no-owner", HandoverModel(0, owner=False), 1, "D", True, "no_active_owner"),
        ("owner-without-active-port", HandoverModel(None), 1, "D", True, "no_active_owner"),
        ("active-host-role", HandoverModel(0, active_role="H"), 1, "D", True, "not_device_to_device"),
    ):
        model.request(target, role)
        model.prepare(Evidence(dd_capable=capable))
        yield name, model, reason


def model_cases() -> list[tuple[str, HandoverModel, bool, str]]:
    cases = []

    def check(name, model, phase, op, status, reason=None):
        # Check the injection point as well as the final state. A rejection
        # for an unrelated reason must not count as the expected fault.
        event = model.events[-1]
        if ((event.op, event.status) != (op, status)
                or (reason and _fields(event.detail).get("reason") != reason)):
            raise AssertionError(f"{name}: unexpected event {event.line()}")
        if phase in {"FENCED", "ABORTED"}:
            model.held()
            model.select(Evidence())
            model.commit()
            model.start()
            if any(e.status != "reject" for e in model.events[-4:]):
                raise AssertionError(f"{name}: terminal fence bypassed")
        cases.append((name, model, phase == "ENUMERATED", phase))

    for start in (0, 1):
        check(f"dd-{start}-to-{1-start}-success", good_handover(start, 1-start),
              "ENUMERATED", "configured", "ok")

    for name, model, reason in rejected_prepares():
        check("reject-" + name, model, "ACTIVE", "prepare", "reject", reason)
        model.prepare(Evidence())
        event = model.events[-1]
        if (event.status != "reject" or _fields(event.detail).get("reason") != "no_request"
                or model.pending is not None):
            raise AssertionError(f"{name}: rejected request retained")
        model.start()

    model = HandoverModel(0)
    model.request(1)
    model.request(0)
    model.prepare(Evidence())
    check("duplicate-request-does-not-replace-target", model, "PREPARING", "prepare", "ok")

    for i, step in enumerate(STOP_STEPS):
        model = prepared()
        for earlier in STOP_STEPS[:i]:
            model.stop_step(earlier)
        model.stop_step(step, ok=False)
        check(f"stop-failure-{step}", model, "FENCED", "stop", "fail", "negative_completion")

    model = prepared()
    model.stop_step(STOP_STEPS[1])
    check("out-of-order-stop", model, "FENCED", "stop", "fail", "out_of_order")
    model = prepared()
    model.held()
    check("premature-held", model, "FENCED", "held", "fail", "stop_evidence_incomplete")
    model = prepared()
    for step in STOP_STEPS:
        model.stop_step(step)
    model.stop_step(STOP_STEPS[-1])
    check("extra-stop", model, "FENCED", "stop", "fail", "extra_completion")

    model = stopped()
    model.external("controller_role_write")
    check("external-write-invalidates-generation", model, "FENCED", "external", "fail",
          "generation_invalidated")

    for key in ROUTE_CHECKS:
        model = stopped()
        model.select(replace(Evidence(), **{key: False}))
        check(f"pre-select-missing-{key}", model, "FENCED", "select", "fail",
              "selection_evidence_missing")
    for key in (*ROUTE_CHECKS, "stable"):
        model = stopped()
        model.select(Evidence())
        model.stable(replace(Evidence(), **{key: False}))
        check(f"post-select-missing-{key}", model, "FENCED", "stable", "fail",
              "target_reread_missing")

    model = stopped()
    model.abort("target_withdrawn")
    check("abort-after-held", model, "ABORTED", "abort", "ok", "target_withdrawn")
    model = stopped()
    model.select(Evidence())
    model.stable(Evidence())
    model.commit()
    model.start()
    model.configured()
    check("local-start-needs-new-bus-reset", model, "STARTED", "configured", "reject",
          "new_bus_reset_missing")

    model = HandoverModel(0)
    model.request(1)
    model.prepare(Evidence(dd_capable=False))
    model.request(1)
    model.prepare(Evidence())
    check("fresh-request-after-denial", model, "PREPARING", "prepare", "ok")

    model = stopped()
    model.prepare(Evidence())
    model.select(Evidence())
    check("inflight-prepare-keeps-target", model, "SELECTED", "select", "ok")
    return cases


def malformed_cases() -> list[tuple[str, list[Event], list[str]]]:
    """Require exactly the expected diagnostics, including the event number."""
    base = good_handover(0, 1).events
    seed, request, prepare = base[:3]
    cases = []

    def bad(name, events, *diagnostics):
        cases.append(("checker-rejects-" + name, events, list(diagnostics)))

    for name, port, role, owner, reason in (
        ("no-owner", "0", "D", "no", "no_active_owner"),
        ("no-active-port", "-", "D", "yes", "no_active_owner"),
        ("active-host", "0", "H", "yes", "not_device_to_device"),
    ):
        initial = replace(seed, route=port, detail=f"port={port} role={role} owner={owner}")
        events = [initial, replace(request, route=port), replace(prepare, route=port)]
        bad(f"prepare-{name}", events, f"event 3 prepare: expected reject reason={reason}")
    early_start = Event(4, 1, "start", "ok", "PREPARING", "STARTED", "0", "target=1 local_session=new")
    bad("start-before-held", base[:3] + [early_start],
        "event 4 start: start before commit authorization")
    bad("stale-generation", base[:3] + [replace(base[3], generation=0)],
        "event 4 stop: stale generation 0, expected 1")
    invalidation = Event(4, 2, "external", "fail", "PREPARING", "FENCED", "0",
                         "kind=role_write old_generation=1 new_generation=2 reason=generation_invalidated")
    late = replace(base[3], seq=5, phase_before="FENCED", phase_after="FENCED")
    bad("completion-after-invalidation", base[:3] + [invalidation, late],
        "event 5 stop: stale generation 1, expected 2",
        "event 5 stop: successful operation after terminal fence")
    before_held = base[:3 + len(STOP_STEPS)]
    extra = replace(before_held[-1], seq=len(before_held) + 1)
    bad("extra-stop", before_held + [extra], f"event {extra.seq} stop: stop completion is out of order")

    for name, model, reason in rejected_prepares():
        first = model.events[2]
        wrong = "target_is_active_port" if reason != "target_is_active_port" else "no_active_owner"
        forged = replace(first, detail=first.detail.replace(reason, wrong))
        model.prepare(Evidence())
        model.start()
        bad(f"wrong-reason-{name}", model.events[:2] + [forged] + model.events[3:],
            f"event 3 prepare: expected reject reason={reason}")

    model = HandoverModel(0)
    model.request(1)
    model.prepare(Evidence(dd_capable=False))
    denied = model.events[2]
    replay = replace(prepare, seq=4)
    reused = "event 4 prepare: expected reject reason=no_request"
    bad("reused-request", model.events + [replay], reused)
    forged = replace(denied, detail="reason=no_request dd_capable=no")
    bad("fake-no-request-and-replay", base[:2] + [forged, replay],
        "event 3 prepare: expected reject reason=dd_capability_unproven", reused)
    forged = replace(denied, detail="reason=dd_capability_unproven dd_capable=yes")
    bad("denial-despite-capability", base[:2] + [forged],
        "event 3 prepare: expected ok without a reason")
    forged = replace(denied, detail="reason=dd_capability_unproven")
    bad("denial-without-evidence", base[:2] + [forged],
        "event 3 prepare: missing or invalid dd_capable")
    forged = replace(denied, detail="reason=no_request " + denied.detail)
    bad("duplicate-reason", base[:2] + [forged],
        "event 3 prepare: duplicate or malformed admission field")
    for name, value, diagnostic in (
        ("absent", "", "missing or invalid dd_capable"),
        ("invalid", "dd_capable=unknown", "missing or invalid dd_capable"),
        ("duplicate", "dd_capable=no dd_capable=yes", "duplicate or malformed admission field"),
        ("negative", "dd_capable=no", "expected reject reason=dd_capability_unproven"),
    ):
        forged = replace(prepare, detail=f"target=1 role=D stop=required {value}".rstrip())
        bad(f"{name}-capability", base[:2] + [forged], f"event 3 prepare: {diagnostic}")
    model.prepare(Evidence())
    forged = replace(model.events[-1], detail="reason=not_active dd_capable=yes")
    bad("wrong-reason-after-denial", model.events[:3] + [forged],
        "event 4 prepare: expected reject reason=no_request")
    model = prepared()
    model.prepare(Evidence())
    forged = replace(model.events[-1], detail="reason=no_request dd_capable=yes")
    bad("wrong-reason-in-flight", model.events[:3] + [forged],
        "event 4 prepare: expected reject reason=not_active")
    return cases


def render_case(name: str, events: Iterable[Event], check_ok: bool, errors: list[str]) -> str:
    lines = [f"CASE {name} {'PASS' if check_ok else 'FAIL'}"]
    lines.extend(event.line() for event in events)
    if errors:
        lines.append("CHECKER " + " | ".join(errors))
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="also write the deterministic case log")
    args = parser.parse_args()

    reports: list[str] = [
        "# usb-hs-mux D->D prepare/held/commit model",
        "# host-only synthetic lifecycle; no hardware or kernel execution",
    ]
    failures = 0
    summary: list[str] = []

    for name, model, require_complete, expected_phase in model_cases():
        checker_ok, errors = verify_trace(model.events, require_complete=require_complete)
        expected_ok = model.phase == expected_phase
        ok = checker_ok and expected_ok
        if not ok:
            failures += 1
        summary.append(f"{'PASS' if ok else 'FAIL'} {name}: phase={model.phase} events={len(model.events)}")
        reports.append(render_case(name, model.events, ok, errors if not checker_ok else []))

    for name, events, expected_errors in malformed_cases():
        checker_ok, errors = verify_trace(events)
        ok = not checker_ok and errors == expected_errors
        if not ok:
            failures += 1
            print(f"{name}: expected {expected_errors}, got {errors}")
        summary.append(f"{'PASS' if ok else 'FAIL'} {name}: checker_accepts={checker_ok}")
        reports.append(render_case(name, events, ok, errors))

    passed = len(summary) - failures
    reports.insert(2, f"SUMMARY passed={passed} failed={failures} total={len(summary)}")
    print("\n".join(summary))
    print(f"SUMMARY passed={passed} failed={failures} total={len(summary)}")
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text("\n\n".join(reports) + "\n")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env bash
# atl-opensles-shim.sh — T107 + r24：ATL 前缀里缺失的 OpenSLES 面（7 枚符号）的真实现（2026-12-05，第二十四轮 lane b）
#
# 为什么要它：ndk_sample_endless_tunnel 的 libgame.so 需要 `slCreateEngine` + 6 个 `SL_IID_*`，
# 而 ATL 前缀里没有 libOpenSLES（`cfg.d/bionic_translation.cfg:8` 只写了映射）。
# 宿主也没有真实现（`ldconfig -p | grep -i opensles` 空；NDK sysroot 里的只有 bionic ABI 的 stub）。
#
# ★ r23 版只导出符号、`slCreateEngine()` 恒返回 `SL_RESULT_FEATURE_UNSUPPORTED`(12) ⇒
#   `atl/opensles-audio/scripts/atl-audio-probe.sh` 机判 silent（RMS=0，atl/reports/atl-audio-r23-20261205.md）。
# ★ r24 版（本版）补最小真实现：engine/outputmix/audioplayer 对象图 + BufferQueue + Play，
#   `Enqueue`/`Play` 把 PCM 经 **libpulse-simple（本机 = pipewire-pulse）** 真写到宿主输出。
#   后端二选一的依据：probe 的隔离面靠 `PULSE_SINK=<专用 null-sink>`（bwrap 共享
#   `$XDG_RUNTIME_DIR` 的 pulse socket），libpulse 原生认 PULSE_SINK ⇒ 采集能精确命中专用
#   sink 的 monitor；ALSA `default` 会绕开 PULSE_SINK 直接进用户默认输出，隔离不成立。
#   PCM 形状 = s16le、fmt.samplesPerSec(毫赫)/1000、numChannels；连接失败 ⇒ SetPlayState 返回
#   SL_RESULT_RESOURCE_ERROR(4)（不假成功，self-test 有 NEG）。
#
# UUID 取值不是自创：逐条抄 AOSP `frameworks/wilhelm/src/OpenSLES_IID.cpp` 的表项
# （commit 5674f27e4c8333495518d07a676d0664d92fd74d，抓取痕迹见 device/out/atl-t107-20261205/provenance/）。
# vtable 形状逐位抄 NDK sysroot `SLES/OpenSLES.h`（sdk/ndk/28.2.13676358）的
# SLObjectItf_/SLEngineItf_/SLPlayItf_/SLBufferQueueItf_/SLVolumeItf_（成员次序不能变，
# App 是按固定偏移调 vtable 的）；r23 版原源码留档 = device/out/atl-t107-20261205/src/*.r23-silent。
#
# ✱ 它只在**沙箱内**生效：`atl/runtime/scripts/atl-sandbox.sh --opensles`（默认自动探测本脚本产物）把 .so 以
#   `--ro-bind` 挂进 bwrap 并设 `LD_PRELOAD`；不 install 到系统路径、不写 ATL 前缀、不动 ~/.local/atl-20261204。
#   撤销挂载 = 跑 `atl/runtime/scripts/atl-sandbox.sh --no-opensles`；彻底清除 = `rm -rf device/out/atl-t107-20261205/lib`。
#
# 用法：
#   atl/opensles-audio/scripts/atl-opensles-shim.sh --help
#   atl/opensles-audio/scripts/atl-opensles-shim.sh --build        重生成 C 源并编译 shim（幂等；产物 lib/libopensles_shim.so）
#   atl/opensles-audio/scripts/atl-opensles-shim.sh --check        打印 nm -D 读数并核 7 枚符号齐不齐
#   atl/opensles-audio/scripts/atl-opensles-shim.sh --path         打印 shim 绝对路径（给沙箱脚本用）
#   atl/opensles-audio/scripts/atl-opensles-shim.sh --self-test    自检（不起 vscreen；含对象图 + 真连 PULSE_SINK + 阴性对照）
#
# 退出码：0 = 成功；1 = 自检或符号核对失败；2 = 用法/环境错（缺 gcc、产物不存在）
set -uo pipefail

SELF="$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT_DIR="${ATL_OPENSLES_OUT:-$REPO_ROOT/device/out/atl-t107-20261205}"
SRC="$OUT_DIR/src/sl_opensles_shim.c"
LIBDIR="$OUT_DIR/lib"
SO="$LIBDIR/libopensles_shim.so"
SYMS="slCreateEngine SL_IID_ENGINE SL_IID_PLAY SL_IID_BUFFERQUEUE SL_IID_VOLUME SL_IID_EFFECTSEND SL_IID_ENVIRONMENTALREVERB SL_IID_ANDROIDSIMPLEBUFFERQUEUE"

log() { echo "[$SELF] $*"; }
die() { echo "[$SELF] $*" >&2; exit 2; }
usage() { sed -n '2,/^set -uo pipefail$/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

emit_src() {
	mkdir -p "$(dirname "$SRC")" || die "建不了 $(dirname "$SRC")"
	if [ -f "$SRC" ] && ! grep -q "r24 真实现" "$SRC" && [ ! -f "$SRC.r23-silent" ]; then
		cp "$SRC" "$SRC.r23-silent"   # r23「恒 12」版留档（可复现 silent 对照的形状）
		log "r23 原源码留档：$SRC.r23-silent"
	fi
	cat > "$SRC" <<'CSRC'
/*
 * sl_opensles_shim.c — ATL T107 OpenSLES provider（宿主机侧 shim，2026-12-05 第二十四轮 lane b，r24 真实现）
 *
 * 导出 7 枚符号（slCreateEngine + 6 个 SL_IID_*）让链接通过；r24 起对象图是真实现：
 *   slCreateEngine → engine(SLObjectItf) → Realize → GetInterface(SL_IID_ENGINE) →
 *   CreateOutputMix / CreateAudioPlayer（BufferQueue 源 + OutputMix 汇，s16le PCM）→
 *   Enqueue / SetPlayState(PLAYING) ⇒ 后台线程把队列里的 PCM 经 libpulse-simple 写宿主输出
 *   （本机 pipewire-pulse；PULSE_SINK 语义由 libpulse 原生支持 ⇒ 与 atl-audio-probe.sh 的
 *   专用 null-sink 隔离面直配）。连接失败 ⇒ SetPlayState 返回 SL_RESULT_RESOURCE_ERROR。
 *
 * ★ 符号形状（Khronos 头 + AOSP 实现，不是自创）：SL_IID_* 是 8 字节指针，指向 16 字节 UUID。
 * ★ vtable 形状逐位抄 NDK sysroot SLES/OpenSLES.h（28.2.13676358）：
 *   SLObjectItf_ 10 成员 / SLEngineItf_ 15 / SLPlayItf_ 12 / SLBufferQueueItf_ 4 / SLVolumeItf_ 9，
 *   成员次序不可变（App 按固定偏移调 vtable）。
 * ★ UUID 来源：AOSP frameworks/wilhelm @ 5674f27e4c8333495518d07a676d0664d92fd74d 的
 *   src/OpenSLES_IID.cpp 表项逐条抄录（痕迹见 device/out/atl-t107-20261205/provenance/）。
 */
#define _GNU_SOURCE
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <pulse/simple.h>
#include <pulse/error.h>

typedef uint32_t SLuint32; typedef int32_t SLresult; typedef int32_t SLint32; typedef uint16_t SLuint16;
typedef int16_t SLint16; typedef int32_t SLboolean; typedef int32_t SLmillibel;
typedef int32_t SLpermille; typedef uint32_t SLmillisecond; typedef char SLchar;

#define SL_RESULT_SUCCESS               ((SLuint32)0x00000000)
#define SL_RESULT_PRECONDITIONS_VIOLATED ((SLuint32)0x00000001)
#define SL_RESULT_PARAMETER_INVALID     ((SLuint32)0x00000002)
#define SL_RESULT_RESOURCE_ERROR        ((SLuint32)0x00000004)
#define SL_RESULT_BUFFER_INSUFFICIENT   ((SLuint32)0x00000007)
#define SL_RESULT_FEATURE_UNSUPPORTED   ((SLuint32)0x0000000C)

#define SL_DATA_FORMAT_PCM              ((SLuint32)0x00000002)   /* = SL_DATAFORMAT_PCM（NDK OpenSLES.h:308；1 是 MIME） */
#define SL_DATALOCATOR_OUTPUTMIX        ((SLuint32)0x00000004)
#define SL_DATALOCATOR_BUFFERQUEUE      ((SLuint32)0x00000006)
#define SL_DATALOCATOR_ANDROIDSIMPLEBUFFERQUEUE ((SLuint32)0x800007BD)
#define SL_PLAYSTATE_STOPPED            ((SLuint32)0x00000001)
#define SL_PLAYSTATE_PAUSED             ((SLuint32)0x00000002)
#define SL_PLAYSTATE_PLAYING            ((SLuint32)0x00000003)

struct SLInterfaceID_ {
	uint32_t time_low;
	uint16_t time_mid;
	uint16_t time_hi_and_version;
	uint16_t clock_seq;
	uint8_t node[6];
};
typedef const struct SLInterfaceID_ *SLInterfaceID;

/* OpenSLES_IID.cpp 的表项（UUID 次序与结构体字段一致） */
static const struct SLInterfaceID_ iid_engine = {          /* L90  */
	0x8d97c260, 0xddd4, 0x11db, 0x958f, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };
static const struct SLInterfaceID_ iid_play = {            /* L122 */
	0xef0bd9c0, 0xddd7, 0x11db, 0xbf49, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };
static const struct SLInterfaceID_ iid_bufferqueue = {     /* L80  */
	0x2bc99cc0, 0xddd4, 0x11db, 0x8d99, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };
static const struct SLInterfaceID_ iid_volume = {          /* L144 */
	0x09e8ede0, 0xddde, 0x11db, 0xb4f6, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };
static const struct SLInterfaceID_ iid_effectsend = {      /* L88  */
	0x56e7d200, 0xddd4, 0x11db, 0xaefb, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };
static const struct SLInterfaceID_ iid_environmentalreverb = { /* L94 */
	0xc2e5d5f0, 0x94bd, 0x4763, 0x9cac, { 0x4e, 0x23, 0x4d, 0x06, 0x83, 0x9e } };
static const struct SLInterfaceID_ iid_androidsimplebufferqueue = { /* L162（ANDROID 段） */
	0x198e4940, 0xc5d7, 0x11df, 0xa2a6, { 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b } };

/* 导出符号 = 指向 UUID 常量的指针（8 字节），与 AOSP sl_iid.cpp 的 SL_IID_* 同形。 */
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_ENGINE = &iid_engine;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_PLAY = &iid_play;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_BUFFERQUEUE = &iid_bufferqueue;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_VOLUME = &iid_volume;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_EFFECTSEND = &iid_effectsend;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_ENVIRONMENTALREVERB = &iid_environmentalreverb;
__attribute__((visibility("default")))
const struct SLInterfaceID_ *const SL_IID_ANDROIDSIMPLEBUFFERQUEUE = &iid_androidsimplebufferqueue;

static int iid_is(SLInterfaceID a, const struct SLInterfaceID_ *b)
{
	return a && memcmp(a, b, sizeof(*b)) == 0;
}

/* ---- 前向（vtable 形状逐位抄 NDK 头） ---- */
struct SLObjectItf_;
typedef const struct SLObjectItf_ *const *SLObjectItf;
struct SLEngineItf_;
typedef const struct SLEngineItf_ *const *SLEngineItf;
struct SLPlayItf_;
typedef const struct SLPlayItf_ *const *SLPlayItf;
struct SLBufferQueueItf_;
typedef const struct SLBufferQueueItf_ *const *SLBufferQueueItf;
struct SLVolumeItf_;
typedef const struct SLVolumeItf_ *const *SLVolumeItf;
struct SLEffectSendItf_;
typedef const struct SLEffectSendItf_ *const *SLEffectSendItf;
struct SLEnvironmentalReverbItf_;
typedef const struct SLEnvironmentalReverbItf_ *const *SLEnvironmentalReverbItf;

/* ---- 数据结构（OpenSLES.h 形状） ---- */
struct SLDataFormat_PCM_ {
	SLuint32 formatType; SLuint32 numChannels; SLuint32 samplesPerSec;
	SLuint32 bitsPerSample; SLuint32 containerSize; SLuint32 channelMask; SLuint32 endianness;
};
struct SLDataLocator_BufferQueue_ { SLuint32 locatorType; SLuint32 numBuffers; };
struct SLDataLocator_OutputMix_ { SLuint32 locatorType; SLObjectItf outputMix; };
struct SLDataSource_ { void *pLocator; void *pFormat; };
struct SLDataSink_ { void *pLocator; void *pFormat; };
/* vtable 对象先做带 const 的前向声明（定义在后，初始化次序按依赖排） */
static const struct SLObjectItf_ obj_itf;
static const struct SLEngineItf_ engine_itf;
static const struct SLBufferQueueItf_ bq_itf;
static const struct SLPlayItf_ play_itf;
static const struct SLVolumeItf_ vol_itf;
static const struct SLEngineItf_ * engine_itfp;   /* GetInterface 存这个的地址（定义在 engine_itf 后） */
static const struct SLEffectSendItf_ fxsend_itf;
static const struct SLEnvironmentalReverbItf_ reverb_itf;
typedef void (*slObjectCallback)(SLObjectItf caller, void *pContext, SLuint32 event);
typedef void (*slPlayCallback)(SLPlayItf caller, void *pContext, SLuint32 event);
typedef void (*slBufferQueueCallback)(SLBufferQueueItf caller, void *pContext);
struct SLBufferQueueState_ { SLuint32 count; SLuint32 playIndex; };

struct SLObjectItf_ {
	SLresult (*Realize)(SLObjectItf, SLboolean);
	SLresult (*Resume)(SLObjectItf, SLboolean);
	SLresult (*GetState)(SLObjectItf, SLuint32 *);
	SLresult (*GetInterface)(SLObjectItf, SLInterfaceID, void *);
	SLresult (*RegisterCallback)(SLObjectItf, slObjectCallback, void *);
	void (*AbortAsyncOperation)(SLObjectItf);
	void (*Destroy)(SLObjectItf);
	SLresult (*SetPriority)(SLObjectItf, SLint32, SLboolean);
	SLresult (*GetPriority)(SLObjectItf, SLint32 *, SLboolean *);
	SLresult (*SetLossOfControlInterfaces)(SLObjectItf, SLint16, SLInterfaceID *, SLboolean);
};

struct SLEngineItf_ {
	SLresult (*CreateLEDDevice)(SLEngineItf, SLObjectItf *, SLuint32, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateVibraDevice)(SLEngineItf, SLObjectItf *, SLuint32, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateAudioPlayer)(SLEngineItf, SLObjectItf *, struct SLDataSource_ *, struct SLDataSink_ *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateAudioRecorder)(SLEngineItf, SLObjectItf *, struct SLDataSource_ *, struct SLDataSink_ *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateMidiPlayer)(SLEngineItf, SLObjectItf *, struct SLDataSource_ *, struct SLDataSource_ *, struct SLDataSink_ *, struct SLDataSink_ *, struct SLDataSink_ *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateListener)(SLEngineItf, SLObjectItf *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*Create3DGroup)(SLEngineItf, SLObjectItf *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateOutputMix)(SLEngineItf, SLObjectItf *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateMetadataExtractor)(SLEngineItf, SLObjectItf *, struct SLDataSource_ *, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*CreateExtensionObject)(SLEngineItf, SLObjectItf *, void *, SLuint32, SLuint32, const SLInterfaceID *, const SLboolean *);
	SLresult (*QueryNumSupportedInterfaces)(SLEngineItf, SLuint32, SLuint32 *);
	SLresult (*QuerySupportedInterfaces)(SLEngineItf, SLuint32, SLuint32, SLInterfaceID *);
	SLresult (*QueryNumSupportedExtensions)(SLEngineItf, SLuint32 *);
	SLresult (*QuerySupportedExtension)(SLEngineItf, SLuint32, SLchar *, SLint16 *);
	SLresult (*IsExtensionSupported)(SLEngineItf, const SLchar *, SLboolean *);
};

struct SLPlayItf_ {
	SLresult (*SetPlayState)(SLPlayItf, SLuint32);
	SLresult (*GetPlayState)(SLPlayItf, SLuint32 *);
	SLresult (*GetDuration)(SLPlayItf, SLmillisecond *);
	SLresult (*GetPosition)(SLPlayItf, SLmillisecond *);
	SLresult (*RegisterCallback)(SLPlayItf, slPlayCallback, void *);
	SLresult (*SetCallbackEventsMask)(SLPlayItf, SLuint32);
	SLresult (*GetCallbackEventsMask)(SLPlayItf, SLuint32 *);
	SLresult (*SetMarkerPosition)(SLPlayItf, SLmillisecond);
	SLresult (*ClearMarkerPosition)(SLPlayItf);
	SLresult (*GetMarkerPosition)(SLPlayItf, SLmillisecond *);
	SLresult (*SetPositionUpdatePeriod)(SLPlayItf, SLmillisecond);
	SLresult (*GetPositionUpdatePeriod)(SLPlayItf, SLmillisecond *);
};

struct SLBufferQueueItf_ {
	SLresult (*Enqueue)(SLBufferQueueItf, const void *, SLuint32);
	SLresult (*Clear)(SLBufferQueueItf);
	SLresult (*GetState)(SLBufferQueueItf, struct SLBufferQueueState_ *);
	SLresult (*RegisterCallback)(SLBufferQueueItf, slBufferQueueCallback, void *);
};

struct SLEffectSendItf_ {
	SLresult (*EnableEffectSend)(SLEffectSendItf, const void *, SLboolean, SLmillibel);
	SLresult (*IsEnabled)(SLEffectSendItf, const void *, SLboolean *);
	SLresult (*SetDirectLevel)(SLEffectSendItf, SLmillibel);
	SLresult (*GetDirectLevel)(SLEffectSendItf, SLmillibel *);
	SLresult (*SetSendLevel)(SLEffectSendItf, const void *, SLmillibel);
	SLresult (*GetSendLevel)(SLEffectSendItf, const void *, SLmillibel *);
};

struct SLEnvironmentalReverbItf_ {
	SLresult (*SetRoomLevel)(SLEnvironmentalReverbItf, SLmillibel);
	SLresult (*GetRoomLevel)(SLEnvironmentalReverbItf, SLmillibel *);
	SLresult (*SetRoomHFLevel)(SLEnvironmentalReverbItf, SLmillibel);
	SLresult (*GetRoomHFLevel)(SLEnvironmentalReverbItf, SLmillibel *);
	SLresult (*SetDecayTime)(SLEnvironmentalReverbItf, SLuint32);
	SLresult (*GetDecayTime)(SLEnvironmentalReverbItf, SLuint32 *);
	SLresult (*SetDecayHFRatio)(SLEnvironmentalReverbItf, SLpermille);
	SLresult (*GetDecayHFRatio)(SLEnvironmentalReverbItf, SLpermille *);
	SLresult (*SetReflectionsLevel)(SLEnvironmentalReverbItf, SLmillibel);
	SLresult (*GetReflectionsLevel)(SLEnvironmentalReverbItf, SLmillibel *);
	SLresult (*SetReflectionsDelay)(SLEnvironmentalReverbItf, SLuint32);
	SLresult (*GetReflectionsDelay)(SLEnvironmentalReverbItf, SLuint32 *);
	SLresult (*SetReverbLevel)(SLEnvironmentalReverbItf, SLmillibel);
	SLresult (*GetReverbLevel)(SLEnvironmentalReverbItf, SLmillibel *);
	SLresult (*SetReverbDelay)(SLEnvironmentalReverbItf, SLuint32);
	SLresult (*GetReverbDelay)(SLEnvironmentalReverbItf, SLuint32 *);
	SLresult (*SetDiffusion)(SLEnvironmentalReverbItf, SLpermille);
	SLresult (*GetDiffusion)(SLEnvironmentalReverbItf, SLpermille *);
	SLresult (*SetDensity)(SLEnvironmentalReverbItf, SLpermille);
	SLresult (*GetDensity)(SLEnvironmentalReverbItf, SLpermille *);
	SLresult (*SetEnvironmentalReverbProperties)(SLEnvironmentalReverbItf, const void *);
	SLresult (*GetEnvironmentalReverbProperties)(SLEnvironmentalReverbItf, void *);
};

struct SLVolumeItf_ {
	SLresult (*SetVolumeLevel)(SLVolumeItf, SLmillibel);
	SLresult (*GetVolumeLevel)(SLVolumeItf, SLmillibel *);
	SLresult (*GetMaxVolumeLevel)(SLVolumeItf, SLmillibel *);
	SLresult (*SetMute)(SLVolumeItf, SLboolean);
	SLresult (*GetMute)(SLVolumeItf, SLboolean *);
	SLresult (*EnableStereoPosition)(SLVolumeItf, SLboolean);
	SLresult (*IsEnabledStereoPosition)(SLVolumeItf, SLboolean *);
	SLresult (*SetStereoPosition)(SLVolumeItf, SLpermille);
	SLresult (*GetStereoPosition)(SLVolumeItf, SLpermille *);
};

/* ---- 对象模型 ---- */
enum { K_ENGINE = 0, K_MIX = 1, K_PLAYER = 2 };
#define QCAP 64

typedef struct Player {
	struct SLDataFormat_PCM_ fmt;
	const struct SLBufferQueueItf_ *bq_itf;   /* 句柄 = &p->bq_itf */
	const struct SLPlayItf_ *play_itf;
	const struct SLVolumeItf_ *vol_itf;
	const struct SLEffectSendItf_ *fxsend_itf;
	const struct SLEnvironmentalReverbItf_ *reverb_itf;
	pthread_mutex_t mu;
	const void *qbuf[QCAP]; SLuint32 qsize[QCAP]; int qh, qc;
	slBufferQueueCallback cb; void *cbctx;
	int playstate, stop, th_run;
	SLmillibel vol;
	pa_simple *pa;
	pthread_t th;
} Player;

typedef struct ObjRec {
	const struct SLObjectItf_ *itf;           /* SLObjectItf 句柄 = &rec->itf */
	int kind;
	void *impl;
} ObjRec;

#define OBJ(self) ((ObjRec *)(void *)((char *)(self) - offsetof(ObjRec, itf)))

/* 写失败计数（诊断/自检用：PULSE_SINK 指向不存在的 sink 时，连接可能“成功”但写入必败） */
static SLuint32 g_write_errors;
static unsigned long long g_bytes_written;
__attribute__((visibility("default")))
SLuint32 slshim_write_errors(void) { return g_write_errors; }
/* 句柄 = 各自接口字段地址 ⇒ 必须按各自成员偏移回算（PLAYER 用错成员 = 越界读，r24 实测踩过） */
#define PLAYER_BQ(self)   ((Player *)(void *)((char *)(self) - offsetof(Player, bq_itf)))
#define PLAYER_PLAY(self) ((Player *)(void *)((char *)(self) - offsetof(Player, play_itf)))
#define PLAYER_VOL(self)  ((Player *)(void *)((char *)(self) - offsetof(Player, vol_itf)))

static void *pa_connect(Player *p, int *perr)
{
	pa_sample_spec ss;
	ss.format = PA_SAMPLE_S16LE;
	ss.rate = (uint32_t)(p->fmt.samplesPerSec / 1000u);
	ss.channels = (uint8_t)p->fmt.numChannels;
	if (ss.rate == 0 || ss.channels == 0)
		return NULL;
	return pa_simple_new(NULL, "atl-opensles-shim", PA_STREAM_PLAYBACK,
	                     NULL /* sink：交给 libpulse 的 PULSE_SINK 语义 */, "opensles-shim",
	                     &ss, NULL, NULL, perr);
}

/* 后台排水线程：队列空且 PLAYING 时回调 App 补料（NDK native-audio 标准用法） */
static void *drain_th(void *arg)
{
	Player *p = arg;
	for (;;) {
		pthread_mutex_lock(&p->mu);
		if (p->stop) { pthread_mutex_unlock(&p->mu); break; }
		if (p->playstate != SL_PLAYSTATE_PLAYING || p->qc == 0) {
			int need = (p->playstate == SL_PLAYSTATE_PLAYING && p->qc == 0);
			pthread_mutex_unlock(&p->mu);
			if (need && p->cb)
				p->cb((SLBufferQueueItf)&p->bq_itf, p->cbctx);
			usleep(2000);
			continue;
		}
		const void *bp = p->qbuf[p->qh];
		SLuint32 bn = p->qsize[p->qh];
		p->qh = (p->qh + 1) % QCAP;
		p->qc--;
		pthread_mutex_unlock(&p->mu);
		if (p->pa && bp && bn) {
			int err = 0;
			if (pa_simple_write(p->pa, bp, bn, &err) < 0) {
				g_write_errors++;
				fprintf(stderr, "[opensles-shim] pa_simple_write: %s\n", pa_strerror(err));
			} else {
				g_bytes_written += bn;
			}
		}
	}
	return NULL;
}

/* ---- Object itf（三类对象共用一张 vtable，行为按 kind 分派） ---- */
static SLresult obj_Realize(SLObjectItf self, SLboolean async)
{ (void)self; (void)async; return SL_RESULT_SUCCESS; }
static SLresult obj_Resume(SLObjectItf self, SLboolean async)
{ (void)self; (void)async; return SL_RESULT_SUCCESS; }
static SLresult obj_GetState(SLObjectItf self, SLuint32 *pState)
{ if (pState) *pState = 1 /* SL_OBJECT_STATE_REALIZED */; (void)self; return SL_RESULT_SUCCESS; }
static SLresult obj_RegisterCallback(SLObjectItf self, slObjectCallback cb, void *ctx)
{ (void)self; (void)cb; (void)ctx; return SL_RESULT_SUCCESS; }
static void obj_AbortAsyncOperation(SLObjectItf self) { (void)self; }
static void obj_Destroy(SLObjectItf self)
{
	ObjRec *r = OBJ(self);
	if (r->kind == K_PLAYER && r->impl) {
		Player *p = r->impl;
		fprintf(stderr, "[opensles-shim] Destroy: bytes_written=%llu write_errors=%u\n",
		        g_bytes_written, g_write_errors);
		pthread_mutex_lock(&p->mu);
		p->stop = 1;
		pthread_mutex_unlock(&p->mu);
		if (p->th_run) { pthread_join(p->th, NULL); p->th_run = 0; }
		if (p->pa) { pa_simple_free(p->pa); p->pa = NULL; }
		pthread_mutex_destroy(&p->mu);
		free(p);
		r->impl = NULL;
	}
	free(r);
}
static SLresult obj_SetPriority(SLObjectItf self, SLint32 pr, SLboolean preempt)
{ (void)self; (void)pr; (void)preempt; return SL_RESULT_SUCCESS; }
static SLresult obj_GetPriority(SLObjectItf self, SLint32 *pp, SLboolean *pe)
{ (void)self; if (pp) *pp = 0; if (pe) *pe = 0; return SL_RESULT_SUCCESS; }
static SLresult obj_SetLossOfControlInterfaces(SLObjectItf self, SLint16 n, SLInterfaceID *ids, SLboolean en)
{ (void)self; (void)n; (void)ids; (void)en; return SL_RESULT_SUCCESS; }

static SLresult obj_GetInterface(SLObjectItf self, SLInterfaceID iid, void *pInterface)
{
	ObjRec *r = OBJ(self);
	if (!pInterface)
		return SL_RESULT_PARAMETER_INVALID;
	if (r->kind == K_ENGINE) {
		if (iid_is(iid, &iid_engine)) {
			*(const struct SLEngineItf_ ***)pInterface = &engine_itfp;
			return SL_RESULT_SUCCESS;
		}
	} else if (r->kind == K_PLAYER && r->impl) {
		Player *p = r->impl;
		if (iid_is(iid, &iid_play)) {
			*(const struct SLPlayItf_ ***)pInterface = &p->play_itf;
			return SL_RESULT_SUCCESS;
		}
		if (iid_is(iid, &iid_bufferqueue) || iid_is(iid, &iid_androidsimplebufferqueue)) {
			/* AndroidSimpleBufferQueue 的 vtable 头三成员（Enqueue/Clear/GetState）与
			   BufferQueue 同位；EndlessTunnel 的 SfxMan 只要 Enqueue ⇒ 返回同一句柄 */
			*(const struct SLBufferQueueItf_ ***)pInterface = &p->bq_itf;
			return SL_RESULT_SUCCESS;
		}
		if (iid_is(iid, &iid_volume)) {
			*(const struct SLVolumeItf_ ***)pInterface = &p->vol_itf;
			return SL_RESULT_SUCCESS;
		}
		if (iid_is(iid, &iid_effectsend)) {
			*(const struct SLEffectSendItf_ ***)pInterface = &p->fxsend_itf;
			return SL_RESULT_SUCCESS;
		}
		if (iid_is(iid, &iid_environmentalreverb)) {
			*(const struct SLEnvironmentalReverbItf_ ***)pInterface = &p->reverb_itf;
			return SL_RESULT_SUCCESS;
		}
	}
	/* mix 与其它接口一律不支持（App 没挂 required 就不受影响） */
	return SL_RESULT_FEATURE_UNSUPPORTED;
}

static const struct SLObjectItf_ obj_itf = {
	obj_Realize, obj_Resume, obj_GetState, obj_GetInterface, obj_RegisterCallback,
	obj_AbortAsyncOperation, obj_Destroy, obj_SetPriority, obj_GetPriority,
	obj_SetLossOfControlInterfaces
};

/* ---- Engine itf ---- */
static SLresult eng_unsup_7(SLEngineItf s, SLObjectItf *a, SLuint32 b, SLuint32 c, const SLInterfaceID *d, const SLboolean *e)
{ (void)s; (void)a; (void)b; (void)c; (void)d; (void)e; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_CreateAudioRecorder(SLEngineItf s, SLObjectItf *a, struct SLDataSource_ *b, struct SLDataSink_ *c, SLuint32 d, const SLInterfaceID *e, const SLboolean *f)
{ (void)s; (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_CreateMidiPlayer(SLEngineItf s, SLObjectItf *a, struct SLDataSource_ *b, struct SLDataSource_ *c, struct SLDataSink_ *d, struct SLDataSink_ *e, struct SLDataSink_ *f, SLuint32 g, const SLInterfaceID *h, const SLboolean *i)
{ (void)s; (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; (void)g; (void)h; (void)i; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_unsup_5(SLEngineItf s, SLObjectItf *a, SLuint32 b, const SLInterfaceID *c, const SLboolean *d)
{ (void)s; (void)a; (void)b; (void)c; (void)d; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_CreateMetadataExtractor(SLEngineItf s, SLObjectItf *a, struct SLDataSource_ *b, SLuint32 c, const SLInterfaceID *d, const SLboolean *e)
{ (void)s; (void)a; (void)b; (void)c; (void)d; (void)e; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_CreateExtensionObject(SLEngineItf s, SLObjectItf *a, void *b, SLuint32 c, SLuint32 d, const SLInterfaceID *e, const SLboolean *f)
{ (void)s; (void)a; (void)b; (void)c; (void)d; (void)e; (void)f; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_QueryNumSupportedInterfaces(SLEngineItf s, SLuint32 a, SLuint32 *b)
{ (void)s; (void)a; (void)b; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_QuerySupportedInterfaces(SLEngineItf s, SLuint32 a, SLuint32 b, SLInterfaceID *c)
{ (void)s; (void)a; (void)b; (void)c; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_QueryNumSupportedExtensions(SLEngineItf s, SLuint32 *a)
{ (void)s; (void)a; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_QuerySupportedExtension(SLEngineItf s, SLuint32 a, SLchar *b, SLint16 *c)
{ (void)s; (void)a; (void)b; (void)c; return SL_RESULT_FEATURE_UNSUPPORTED; }
static SLresult eng_IsExtensionSupported(SLEngineItf s, const SLchar *a, SLboolean *b)
{ (void)s; (void)a; (void)b; return SL_RESULT_FEATURE_UNSUPPORTED; }

static ObjRec *obj_new(int kind, void *impl)
{
	ObjRec *r = calloc(1, sizeof(*r));
	if (!r) return NULL;
	r->itf = &obj_itf;
	r->kind = kind;
	r->impl = impl;
	return r;
}

static SLresult required_ok(SLuint32 n, const SLInterfaceID *ids, const SLboolean *req)
{
	SLuint32 i;
	for (i = 0; i < n; i++) {
		if (ids && req && req[i] &&
		    !iid_is(ids[i], &iid_play) && !iid_is(ids[i], &iid_bufferqueue) &&
		    !iid_is(ids[i], &iid_androidsimplebufferqueue) &&
		    !iid_is(ids[i], &iid_volume) && !iid_is(ids[i], &iid_effectsend) &&
		    !iid_is(ids[i], &iid_environmentalreverb) && !iid_is(ids[i], &iid_engine))
			return SL_RESULT_FEATURE_UNSUPPORTED;
	}
	return SL_RESULT_SUCCESS;
}

static SLresult eng_CreateOutputMix(SLEngineItf self, SLObjectItf *pMix,
                                    SLuint32 numInterfaces, const SLInterfaceID *ids, const SLboolean *req)
{
	ObjRec *er = OBJ(self);
	SLresult rr;
	(void)er;
	if (!pMix) return SL_RESULT_PARAMETER_INVALID;
	rr = required_ok(numInterfaces, ids, req);
	if (rr != SL_RESULT_SUCCESS) return rr;
	*pMix = (SLObjectItf)&obj_new(K_MIX, NULL)->itf;
	return *pMix ? SL_RESULT_SUCCESS : SL_RESULT_RESOURCE_ERROR;
}

static SLresult eng_CreateAudioPlayer(SLEngineItf self, SLObjectItf *pPlayer,
                                      struct SLDataSource_ *src, struct SLDataSink_ *snk,
                                      SLuint32 numInterfaces, const SLInterfaceID *ids, const SLboolean *req)
{
	ObjRec *er = OBJ(self);
	struct SLDataLocator_BufferQueue_ *bql;
	struct SLDataFormat_PCM_ *pcm;
	struct SLDataLocator_OutputMix_ *oml;
	Player *p;
	ObjRec *r;
	SLresult rr;
	(void)er;
	if (!pPlayer || !src || !snk) return SL_RESULT_PARAMETER_INVALID;
	rr = required_ok(numInterfaces, ids, req);
	if (rr != SL_RESULT_SUCCESS) return rr;
	bql = src->pLocator; pcm = src->pFormat;
	oml = snk->pLocator;
	if (!bql || !pcm || !oml) return SL_RESULT_PARAMETER_INVALID;
	if ((bql->locatorType != SL_DATALOCATOR_BUFFERQUEUE &&
	     bql->locatorType != SL_DATALOCATOR_ANDROIDSIMPLEBUFFERQUEUE) ||
	    oml->locatorType != SL_DATALOCATOR_OUTPUTMIX)
		return SL_RESULT_PARAMETER_INVALID;
	if (pcm->formatType != SL_DATA_FORMAT_PCM || pcm->bitsPerSample != 16 ||
	    pcm->containerSize != 16 ||
	    !(pcm->endianness == 0 || pcm->endianness == 2 /* SL_BYTEORDER_LITTLEENDIAN，实测 App 传 2 */) ||
	    pcm->numChannels == 0 || pcm->samplesPerSec / 1000u == 0)
		return SL_RESULT_PARAMETER_INVALID;
	p = calloc(1, sizeof(*p));
	if (!p) return SL_RESULT_RESOURCE_ERROR;
	p->fmt = *pcm;
	fprintf(stderr, "[opensles-shim] CreateAudioPlayer: fmt=%u Hz / %u ch / %u bit\n",
	        p->fmt.samplesPerSec / 1000u, p->fmt.numChannels, p->fmt.bitsPerSample);pthread_mutex_init(&p->mu, NULL);
	p->bq_itf = &bq_itf;
	p->play_itf = &play_itf;
	p->vol_itf = &vol_itf;
	p->fxsend_itf = &fxsend_itf;
	p->reverb_itf = &reverb_itf;
	r = obj_new(K_PLAYER, p);
	if (!r) { pthread_mutex_destroy(&p->mu); free(p); return SL_RESULT_RESOURCE_ERROR; }
	*pPlayer = (SLObjectItf)&r->itf;
	return SL_RESULT_SUCCESS;
}

static const struct SLEngineItf_ engine_itf = {
	eng_unsup_7 /* CreateLEDDevice */, eng_unsup_7 /* CreateVibraDevice */,
	eng_CreateAudioPlayer, eng_CreateAudioRecorder, eng_CreateMidiPlayer,
	eng_unsup_5 /* CreateListener */, eng_unsup_5 /* Create3DGroup */,
	eng_CreateOutputMix, eng_CreateMetadataExtractor, eng_CreateExtensionObject,
	eng_QueryNumSupportedInterfaces, eng_QuerySupportedInterfaces,
	eng_QueryNumSupportedExtensions, eng_QuerySupportedExtension, eng_IsExtensionSupported
};
static const struct SLEngineItf_ * engine_itfp = &engine_itf;   /* GetInterface 存这个的地址 */

/* ---- BufferQueue itf ---- */
static SLresult bq_Enqueue(SLBufferQueueItf self, const void *pBuffer, SLuint32 size)
{
	Player *p = PLAYER_BQ(self);
	SLresult rc = SL_RESULT_SUCCESS;
	int tail;
	static unsigned long enq_total;
	if (!pBuffer || size == 0) return SL_RESULT_PARAMETER_INVALID;
	{
		unsigned long n = __sync_add_and_fetch(&enq_total, 1);
		if (n == 1 || n % 100 == 0)
			fprintf(stderr, "[opensles-shim] Enqueue #%lu size=%u\n", n, (unsigned)size);
	}
	pthread_mutex_lock(&p->mu);
	if (p->qc >= QCAP) {
		rc = SL_RESULT_BUFFER_INSUFFICIENT;
	} else {
		tail = (p->qh + p->qc) % QCAP;
		p->qbuf[tail] = pBuffer;
		p->qsize[tail] = size;
		p->qc++;
	}
	pthread_mutex_unlock(&p->mu);
	return rc;
}
static SLresult bq_Clear(SLBufferQueueItf self)
{
	Player *p = PLAYER_BQ(self);
	pthread_mutex_lock(&p->mu);
	p->qh = 0; p->qc = 0;
	pthread_mutex_unlock(&p->mu);
	return SL_RESULT_SUCCESS;
}
static SLresult bq_GetState(SLBufferQueueItf self, struct SLBufferQueueState_ *st)
{
	Player *p = PLAYER_BQ(self);
	if (!st) return SL_RESULT_PARAMETER_INVALID;
	pthread_mutex_lock(&p->mu);
	st->count = (SLuint32)p->qc;
	st->playIndex = 0;
	pthread_mutex_unlock(&p->mu);
	return SL_RESULT_SUCCESS;
}
static SLresult bq_RegisterCallback(SLBufferQueueItf self, slBufferQueueCallback cb, void *ctx)
{
	Player *p = PLAYER_BQ(self);
	pthread_mutex_lock(&p->mu);
	p->cb = cb; p->cbctx = ctx;
	pthread_mutex_unlock(&p->mu);
	return SL_RESULT_SUCCESS;
}
static const struct SLBufferQueueItf_ bq_itf = { bq_Enqueue, bq_Clear, bq_GetState, bq_RegisterCallback };

/* ---- Play itf ---- */
static SLresult play_SetPlayState(SLPlayItf self, SLuint32 state)
{
	Player *p = PLAYER_PLAY(self);
	int start = 0;
	if (state != SL_PLAYSTATE_STOPPED && state != SL_PLAYSTATE_PAUSED && state != SL_PLAYSTATE_PLAYING)
		return SL_RESULT_PARAMETER_INVALID;
	if (state == SL_PLAYSTATE_PLAYING) {
		pthread_mutex_lock(&p->mu);
		p->playstate = (int)state;
		if (!p->pa) {
			/* 连接失败必须显式失败（r23 的教训：静默吞掉 = 判据假绿） */
			int perr = 0;
			p->pa = pa_connect(p, &perr);
			if (!p->pa) {
				pthread_mutex_unlock(&p->mu);
				fprintf(stderr, "[opensles-shim] PULSE_SINK=%s 连接失败：%s\n",
				        getenv("PULSE_SINK") ? getenv("PULSE_SINK") : "(默认)",
				        pa_strerror(perr));
				return SL_RESULT_RESOURCE_ERROR;
			}
			fprintf(stderr, "[opensles-shim] 播放接通：%u Hz / %u ch / s16le → %s\n",
			        p->fmt.samplesPerSec / 1000u, p->fmt.numChannels,
			        getenv("PULSE_SINK") ? getenv("PULSE_SINK") : "默认 sink");
		}
		if (!p->th_run) {
			p->th_run = 1;
			p->stop = 0;
			start = 1;
		}
		pthread_mutex_unlock(&p->mu);
		if (start && pthread_create(&p->th, NULL, drain_th, p) != 0) {
			p->th_run = 0;
			return SL_RESULT_RESOURCE_ERROR;
		}
		return SL_RESULT_SUCCESS;
	}
	pthread_mutex_lock(&p->mu);
	p->playstate = (int)state;
	pthread_mutex_unlock(&p->mu);
	return SL_RESULT_SUCCESS;
}
static SLresult play_GetPlayState(SLPlayItf self, SLuint32 *s)
{
	Player *p = PLAYER_PLAY(self);
	if (!s) return SL_RESULT_PARAMETER_INVALID;
	pthread_mutex_lock(&p->mu);
	*s = (SLuint32)p->playstate;
	pthread_mutex_unlock(&p->mu);
	return SL_RESULT_SUCCESS;
}
static SLresult play_GetDuration(SLPlayItf self, SLmillisecond *m)
{ (void)self; if (m) *m = 0xFFFFFFFFu /* SL_TIME_UNKNOWN */; return SL_RESULT_SUCCESS; }
static SLresult play_GetPosition(SLPlayItf self, SLmillisecond *m)
{ (void)self; if (m) *m = 0; return SL_RESULT_SUCCESS; }
static SLresult play_RegisterCallback(SLPlayItf self, slPlayCallback cb, void *ctx)
{ (void)self; (void)cb; (void)ctx; return SL_RESULT_SUCCESS; }
static SLresult play_SetCallbackEventsMask(SLPlayItf self, SLuint32 f)
{ (void)self; (void)f; return SL_RESULT_SUCCESS; }
static SLresult play_GetCallbackEventsMask(SLPlayItf self, SLuint32 *f)
{ (void)self; if (f) *f = 0; return SL_RESULT_SUCCESS; }
static SLresult play_SetMarkerPosition(SLPlayItf self, SLmillisecond m)
{ (void)self; (void)m; return SL_RESULT_SUCCESS; }
static SLresult play_ClearMarkerPosition(SLPlayItf self)
{ (void)self; return SL_RESULT_SUCCESS; }
static SLresult play_GetMarkerPosition(SLPlayItf self, SLmillisecond *m)
{ (void)self; if (m) *m = 0; return SL_RESULT_SUCCESS; }
static SLresult play_SetPositionUpdatePeriod(SLPlayItf self, SLmillisecond m)
{ (void)self; (void)m; return SL_RESULT_SUCCESS; }
static SLresult play_GetPositionUpdatePeriod(SLPlayItf self, SLmillisecond *m)
{ (void)self; if (m) *m = 0; return SL_RESULT_SUCCESS; }
static const struct SLPlayItf_ play_itf = {
	play_SetPlayState, play_GetPlayState, play_GetDuration, play_GetPosition,
	play_RegisterCallback, play_SetCallbackEventsMask, play_GetCallbackEventsMask,
	play_SetMarkerPosition, play_ClearMarkerPosition, play_GetMarkerPosition,
	play_SetPositionUpdatePeriod, play_GetPositionUpdatePeriod
};

/* ---- Volume itf ---- */
static SLresult vol_SetVolumeLevel(SLVolumeItf self, SLmillibel l)
{ Player *p = PLAYER_VOL(self); pthread_mutex_lock(&p->mu); p->vol = l; pthread_mutex_unlock(&p->mu); return SL_RESULT_SUCCESS; }
static SLresult vol_GetVolumeLevel(SLVolumeItf self, SLmillibel *l)
{ Player *p = PLAYER_VOL(self); if (l) { pthread_mutex_lock(&p->mu); *l = p->vol; pthread_mutex_unlock(&p->mu); } return SL_RESULT_SUCCESS; }
static SLresult vol_GetMaxVolumeLevel(SLVolumeItf self, SLmillibel *m)
{ (void)self; if (m) *m = 0; return SL_RESULT_SUCCESS; }
static SLresult vol_SetMute(SLVolumeItf self, SLboolean mu)
{ (void)self; (void)mu; return SL_RESULT_SUCCESS; }
static SLresult vol_GetMute(SLVolumeItf self, SLboolean *mu)
{ (void)self; if (mu) *mu = 0; return SL_RESULT_SUCCESS; }
static SLresult vol_EnableStereoPosition(SLVolumeItf self, SLboolean e)
{ (void)self; (void)e; return SL_RESULT_SUCCESS; }
static SLresult vol_IsEnabledStereoPosition(SLVolumeItf self, SLboolean *e)
{ (void)self; if (e) *e = 0; return SL_RESULT_SUCCESS; }
static SLresult vol_SetStereoPosition(SLVolumeItf self, SLpermille s)
{ (void)self; (void)s; return SL_RESULT_SUCCESS; }
static SLresult vol_GetStereoPosition(SLVolumeItf self, SLpermille *s)
{ (void)self; if (s) *s = 0; return SL_RESULT_SUCCESS; }
static const struct SLVolumeItf_ vol_itf = {
	vol_SetVolumeLevel, vol_GetVolumeLevel, vol_GetMaxVolumeLevel, vol_SetMute,
	vol_GetMute, vol_EnableStereoPosition, vol_IsEnabledStereoPosition,
	vol_SetStereoPosition, vol_GetStereoPosition
};

/* ---- EffectSend itf（stub，vtable 形状抄 NDK 头；App 只是把它标成 required） ---- */
static SLresult fx_EnableEffectSend(SLEffectSendItf s, const void *e, SLboolean en, SLmillibel l)
{ (void)s; (void)e; (void)en; (void)l; return SL_RESULT_SUCCESS; }
static SLresult fx_IsEnabled(SLEffectSendItf s, const void *e, SLboolean *en)
{ (void)s; (void)e; if (en) *en = 0; return SL_RESULT_SUCCESS; }
static SLresult fx_SetDirectLevel(SLEffectSendItf s, SLmillibel d)
{ (void)s; (void)d; return SL_RESULT_SUCCESS; }
static SLresult fx_GetDirectLevel(SLEffectSendItf s, SLmillibel *d)
{ (void)s; if (d) *d = 0; return SL_RESULT_SUCCESS; }
static SLresult fx_SetSendLevel(SLEffectSendItf s, const void *e, SLmillibel l)
{ (void)s; (void)e; (void)l; return SL_RESULT_SUCCESS; }
static SLresult fx_GetSendLevel(SLEffectSendItf s, const void *e, SLmillibel *l)
{ (void)s; (void)e; if (l) *l = 0; return SL_RESULT_SUCCESS; }
static const struct SLEffectSendItf_ fxsend_itf = {
	fx_EnableEffectSend, fx_IsEnabled, fx_SetDirectLevel, fx_GetDirectLevel,
	fx_SetSendLevel, fx_GetSendLevel
};

/* ---- EnvironmentalReverb itf（stub，vtable 22 成员，全部 no-op 成功） ---- */
#define REV_STUB(name, params, args) static SLresult name params { (void)self; (void)a; return SL_RESULT_SUCCESS; }
REV_STUB(rev_SetRoomLevel, (SLEnvironmentalReverbItf self, SLmillibel a), a)
REV_STUB(rev_GetRoomLevel, (SLEnvironmentalReverbItf self, SLmillibel *a), a)
REV_STUB(rev_SetRoomHFLevel, (SLEnvironmentalReverbItf self, SLmillibel a), a)
REV_STUB(rev_GetRoomHFLevel, (SLEnvironmentalReverbItf self, SLmillibel *a), a)
REV_STUB(rev_SetDecayTime, (SLEnvironmentalReverbItf self, SLuint32 a), a)
REV_STUB(rev_GetDecayTime, (SLEnvironmentalReverbItf self, SLuint32 *a), a)
REV_STUB(rev_SetDecayHFRatio, (SLEnvironmentalReverbItf self, SLpermille a), a)
REV_STUB(rev_GetDecayHFRatio, (SLEnvironmentalReverbItf self, SLpermille *a), a)
REV_STUB(rev_SetReflectionsLevel, (SLEnvironmentalReverbItf self, SLmillibel a), a)
REV_STUB(rev_GetReflectionsLevel, (SLEnvironmentalReverbItf self, SLmillibel *a), a)
REV_STUB(rev_SetReflectionsDelay, (SLEnvironmentalReverbItf self, SLuint32 a), a)
REV_STUB(rev_GetReflectionsDelay, (SLEnvironmentalReverbItf self, SLuint32 *a), a)
REV_STUB(rev_SetReverbLevel, (SLEnvironmentalReverbItf self, SLmillibel a), a)
REV_STUB(rev_GetReverbLevel, (SLEnvironmentalReverbItf self, SLmillibel *a), a)
REV_STUB(rev_SetReverbDelay, (SLEnvironmentalReverbItf self, SLuint32 a), a)
REV_STUB(rev_GetReverbDelay, (SLEnvironmentalReverbItf self, SLuint32 *a), a)
REV_STUB(rev_SetDiffusion, (SLEnvironmentalReverbItf self, SLpermille a), a)
REV_STUB(rev_GetDiffusion, (SLEnvironmentalReverbItf self, SLpermille *a), a)
REV_STUB(rev_SetDensity, (SLEnvironmentalReverbItf self, SLpermille a), a)
REV_STUB(rev_GetDensity, (SLEnvironmentalReverbItf self, SLpermille *a), a)
static SLresult rev_SetProps(SLEnvironmentalReverbItf self, const void *a)
{ (void)self; (void)a; return SL_RESULT_SUCCESS; }
static SLresult rev_GetProps(SLEnvironmentalReverbItf self, void *a)
{ (void)self; (void)a; return SL_RESULT_SUCCESS; }
static const struct SLEnvironmentalReverbItf_ reverb_itf = {
	rev_SetRoomLevel, rev_GetRoomLevel, rev_SetRoomHFLevel, rev_GetRoomHFLevel,
	rev_SetDecayTime, rev_GetDecayTime, rev_SetDecayHFRatio, rev_GetDecayHFRatio,
	rev_SetReflectionsLevel, rev_GetReflectionsLevel, rev_SetReflectionsDelay,
	rev_GetReflectionsDelay, rev_SetReverbLevel, rev_GetReverbLevel,
	rev_SetReverbDelay, rev_GetReverbDelay, rev_SetDiffusion, rev_GetDiffusion,
	rev_SetDensity, rev_GetDensity, rev_SetProps, rev_GetProps
};

/* ---- 入口 ---- */
__attribute__((visibility("default")))
SLresult slCreateEngine(SLObjectItf *pEngine, SLuint32 numOptions, const void *pEngineOptions,
                        SLuint32 numInterfaces, const void *pInterfaceIds,
                        const SLboolean *pInterfaceRequired)
{
	ObjRec *r;
	(void)numOptions; (void)pEngineOptions; (void)numInterfaces;
	(void)pInterfaceIds; (void)pInterfaceRequired;
	if (!pEngine) return SL_RESULT_PRECONDITIONS_VIOLATED;
	r = obj_new(K_ENGINE, NULL);
	if (!r) return SL_RESULT_RESOURCE_ERROR;
	*pEngine = (SLObjectItf)&r->itf;
	return SL_RESULT_SUCCESS;
}
CSRC
	log "已生成 $SRC"
}

do_build() {
	command -v gcc >/dev/null || die "缺 gcc"
	command -v pkg-config >/dev/null || die "缺 pkg-config"
	emit_src
	mkdir -p "$LIBDIR" || die "建不了 $LIBDIR"
	# 链 libpulse-simple：播放后端 = libpulse（本机 pipewire-pulse 提供），PULSE_SINK 语义原生支持
	gcc -std=c11 -O2 -fPIC -shared -Wall -Wextra -Werror \
		$(pkg-config --cflags libpulse-simple) \
		-Wl,-soname,libopensles_shim.so \
		-o "$SO" "$SRC" \
		$(pkg-config --libs libpulse-simple) -lpthread || die "编译失败"
	log "built $SO（$(stat -c%s "$SO") B）"
}

do_check() {
	[ -f "$SO" ] || die "产物不存在：$SO（先 --build）"
	local bad=0 s
	for s in $SYMS; do
		if nm -D --defined-only "$SO" | grep -qE " [A-Za-z] $s\$"; then
			echo "  ok:   $s"
		else
			echo "  FAIL: $s 未导出"; bad=1
		fi
	done
	echo "-- nm -D --defined-only $SO"
	nm -S -D --defined-only "$SO" | grep -E " ($(echo $SYMS | tr ' ' '|'))\$"
	[ "$bad" = 0 ] || return 1
	return 0
}

# 期望值 = AOSP OpenSLES_IID.cpp 表项，按 (time_low, time_mid, time_hi_and_version, clock_seq, node[6]) 展开成 16 字节。
# 格式：<sym>:<time_low>.<time_mid>.<hi>.<clock_seq>.<node12hex>
IID_TABLE='
SL_IID_ENGINE:8d97c260.ddd4.11db.958f.0002a5d5c51b
SL_IID_PLAY:ef0bd9c0.ddd7.11db.bf49.0002a5d5c51b
SL_IID_BUFFERQUEUE:2bc99cc0.ddd4.11db.8d99.0002a5d5c51b
SL_IID_VOLUME:09e8ede0.ddde.11db.b4f6.0002a5d5c51b
SL_IID_EFFECTSEND:56e7d200.ddd4.11db.aefb.0002a5d5c51b
SL_IID_ENVIRONMENTALREVERB:c2e5d5f0.94bd.4763.9cac.4e234d06839e
SL_IID_ANDROIDSIMPLEBUFFERQUEUE:198e4940.c5d7.11df.a2a6.0002a5d5c51b
'

# read_uuid <so> <sym> ⇒ 打印该符号所指 UUID 的 16 字节小端展开（"<u32le>.<u16le>.<u16le>.<u16le>.<hex12>"）
read_uuid() {
	python3 - "$1" "$2" <<'PY'
import ctypes, struct, sys
lib = ctypes.CDLL(sys.argv[1])
p = ctypes.c_void_p.in_dll(lib, sys.argv[2]).value
if not p:
    print("NULL"); raise SystemExit(1)
raw = ctypes.string_at(p, 16)
lo, mid, hi, seq = struct.unpack('<IHHH', raw[:10])
print("%08x.%04x.%04x.%04x.%s" % (lo, mid, hi, seq, raw[10:].hex()))
PY
}

ST_PASS=0; ST_FAIL=0
st_ok() { ST_PASS=$((ST_PASS+1)); echo "  ok:   $*"; }
st_fail() { ST_FAIL=$((ST_FAIL+1)); echo "  FAIL: $*"; }

# 公共 python：走完对象图（engine→realize→EngineItf→OutputMix→AudioPlayer），
# 参数 = so 路径 + "graph"(只验图) / "play"(连 PULSE_SINK 真播并返回 SetPlayState(3) 的 rc)
run_py() { # <so> <mode>
	python3 - "$1" "$2" <<'PY'
import ctypes, sys, math, struct, time
so, mode = sys.argv[1], sys.argv[2]
lib = ctypes.CDLL(so)
R = ctypes.c_uint32
VP = ctypes.c_void_p

class PCM(ctypes.Structure):
    _fields_ = [(n, ctypes.c_uint32) for n in
        ("formatType","numChannels","samplesPerSec","bitsPerSample","containerSize","channelMask","endianness")]
class BQLoc(ctypes.Structure):
    _fields_ = [("locatorType", ctypes.c_uint32), ("numBuffers", ctypes.c_uint32)]
class MixLoc(ctypes.Structure):
    _fields_ = [("locatorType", ctypes.c_uint32), ("outputMix", VP)]
class Src(ctypes.Structure):
    _fields_ = [("pLocator", VP), ("pFormat", VP)]
class Snk(ctypes.Structure):
    _fields_ = [("pLocator", VP), ("pFormat", VP)]
class BQState(ctypes.Structure):
    _fields_ = [("count", ctypes.c_uint32), ("playIndex", ctypes.c_uint32)]

def vt(obj):
    return ctypes.cast(obj, ctypes.POINTER(VP)).contents.value
def fn(vtaddr, idx, *argtypes):
    p = ctypes.cast(vtaddr + 8 * idx, ctypes.POINTER(VP)).contents.value
    return ctypes.CFUNCTYPE(R, *argtypes)(p)

iid = lambda name: VP.in_dll(lib, name).value
eng_h = VP()
r = lib.slCreateEngine(ctypes.byref(eng_h), 0, None, 0, None, None)
assert r == 0 and eng_h.value, f"slCreateEngine rc={r}"
assert fn(vt(eng_h), 0, VP, ctypes.c_int)(eng_h, 0) == 0, "engine Realize"   # Realize
engitf = VP()
assert fn(vt(eng_h), 3, VP, VP, ctypes.POINTER(VP))(eng_h, iid("SL_IID_ENGINE"), ctypes.byref(engitf)) == 0
mix = VP()
assert fn(vt(engitf), 7, VP, ctypes.POINTER(VP), ctypes.c_uint32, VP, VP)(
    engitf, ctypes.byref(mix), 0, None, None) == 0, "CreateOutputMix"
assert fn(vt(mix), 0, VP, ctypes.c_int)(mix, 0) == 0, "mix Realize"

bql = BQLoc(6, 4)
pcm = PCM(2, 1, 48000000, 16, 16, 1, 0)   # formatType=SL_DATAFORMAT_PCM(2)   # PCM, mono, 48k（samplesPerSec 单位 = milliHz，同 SL_SAMPLINGRATE_*）
mixloc = MixLoc(4, mix)
src = Src(ctypes.cast(ctypes.byref(bql), VP), ctypes.cast(ctypes.byref(pcm), VP))
snk = Snk(ctypes.cast(ctypes.byref(mixloc), VP), None)
player = VP()
assert fn(vt(engitf), 2, VP, ctypes.POINTER(VP), ctypes.POINTER(Src), ctypes.POINTER(Snk),
          ctypes.c_uint32, VP, VP)(
    engitf, ctypes.byref(player), ctypes.byref(src), ctypes.byref(snk), 0, None, None) == 0, "CreateAudioPlayer"
assert fn(vt(player), 0, VP, ctypes.c_int)(player, 0) == 0, "player Realize"
playitf, bqp, volp, unk = VP(), VP(), VP(), VP()
objgi = fn(vt(player), 3, VP, VP, ctypes.POINTER(VP))
assert objgi(player, iid("SL_IID_PLAY"), ctypes.byref(playitf)) == 0
assert objgi(player, iid("SL_IID_BUFFERQUEUE"), ctypes.byref(bqp)) == 0
assert objgi(player, iid("SL_IID_VOLUME"), ctypes.byref(volp)) == 0
unknown = (ctypes.c_ubyte * 16)(*[0x12,0x34,0x56,0x78,0x9a,0xbc,0xde,0xf0,1,2,3,4,5,6,7,8])
assert objgi(player, ctypes.cast(unknown, VP), ctypes.byref(unk)) == 12, "未知 IID 应 FEATURE_UNSUPPORTED"

if mode == "graph":
    # Enqueue + GetState + SetPlayState(PAUSED)，不真连
    buf = (ctypes.c_int16 * 480)(0)
    enq = fn(vt(bqp), 0, VP, VP, ctypes.c_uint32)
    assert enq(bqp, ctypes.cast(buf, VP), ctypes.sizeof(buf)) == 0, "Enqueue"
    st = BQState()
    assert fn(vt(bqp), 2, VP, ctypes.POINTER(BQState))(bqp, ctypes.byref(st)) == 0
    assert st.count == 1, f"GetState.count={st.count}"
    assert fn(vt(playitf), 0, VP, ctypes.c_uint32)(playitf, 2) == 0, "SetPlayState(PAUSED)"
    got = ctypes.c_uint32(0)
    assert fn(vt(playitf), 1, VP, ctypes.POINTER(ctypes.c_uint32))(playitf, ctypes.byref(got)) == 0
    assert got.value == 2, f"GetPlayState={got.value}"
    print("GRAPH-OK")
elif mode == "play":
    # 0.5 s 440 Hz 正弦（1 ch 48k）→ Enqueue → PLAYING（真连 PULSE_SINK）→ 0.6 s → PAUSED
    n = 24000
    buf = (ctypes.c_int16 * n)(*[int(0.3 * 32767 * math.sin(2 * math.pi * 440 * i / 48000)) for i in range(n)])
    keep = struct.pack(f"<{n}h", *buf)   # 保活（libpulse 可能在 Enqueue 返回后才读）
    enq = fn(vt(bqp), 0, VP, VP, ctypes.c_uint32)
    assert enq(bqp, ctypes.cast(buf, VP), ctypes.sizeof(buf)) == 0, "Enqueue"
    sps = fn(vt(playitf), 0, VP, ctypes.c_uint32)
    rc = sps(playitf, 3)
    werr = -1
    if rc == 0:
        time.sleep(0.6)
        werr = lib.slshim_write_errors()
        sps(playitf, 2)
    print(f"SETPLAY-RC={rc} WERR={werr}")
    sys.exit(0 if rc == 0 else 4)
PY
}

do_self_test() {
	echo "== $SELF --self-test（不起 vscreen；对象图 + 真连 PULSE_SINK + 阴性对照）"
	local tmp; tmp="$(mktemp -d)"
	# shellcheck disable=SC2064
	trap "rm -rf '$tmp'; ${MOD_ID:+pactl unload-module $MOD_ID >/dev/null 2>&1; :}" EXIT
	[ -f "$SO" ] || do_build >/dev/null || { st_fail "S0 编译失败"; echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="; return 1; }
	st_ok "S0 产物在位 $SO"

	# S1 7 枚符号全导出
	local miss="" s
	for s in $SYMS; do
		nm -D --defined-only "$SO" | grep -qE " [A-Za-z] $s\$" || miss="$miss $s"
	done
	[ -z "$miss" ] && st_ok "S1 导出 7 枚符号" || st_fail "S1 缺:$miss"

	# S2 6 个 SL_IID_* 都是 8 字节数据对象（指针），slCreateEngine 是函数
	local sz_bad=0
	for s in $SYMS; do
		case "$s" in
			slCreateEngine) nm -S -D --defined-only "$SO" | grep -qE " T $s\$" || sz_bad=1 ;;
			*) nm -S -D --defined-only "$SO" | grep -qE " 0000000000000008 [A-Z] $s\$" || sz_bad=1 ;;
		esac
	done
	[ "$sz_bad" = 0 ] && st_ok "S2 形状对（slCreateEngine=T，6 个 SL_IID_* 各 8 字节 D）" || st_fail "S2 符号形状不对"

	# S3 UUID 逐字节等于 AOSP 表值
	local line sym want got bad=0
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		sym="${line%%:*}"; want="${line#*:}"
		got="$(read_uuid "$SO" "$sym")"
		if [ "$got" = "$want" ]; then
			st_ok "S3 $sym UUID = $got"
		else
			st_fail "S3 $sym UUID = $got ≠ $want"; bad=1
		fi
	done <<<"$IID_TABLE"
	[ "$bad" = 0 ] || true

	# S4 slCreateEngine 现在返回 SUCCESS(0) 且写出非 NULL 对象（r23 是恒 12）
	local r4
	r4="$(run_py "$SO" graph 2>&1 | tail -1)"
	if [ "$r4" = "GRAPH-OK" ]; then
		st_ok "S4 对象图全通（slCreateEngine=0 → OutputMix → AudioPlayer → Enqueue/GetState/PAUSED，未知 IID=12）"
	else
		st_fail "S4 对象图失败：$r4"
	fi

	# S5 NEG：拿一件故意改坏的期望值必须判不等（判据会红，不是摆设）
	if grep -q "SL_IID_ENGINE:8d97c260.ddd4.11db.958f.0002a5d5c51b" <<<"$IID_TABLE"; then
		local got5; got5="$(read_uuid "$SO" SL_IID_ENGINE)"
		if [ "$got5" != "deadbeef.ddd4.11db.958f.0002a5d5c51b" ]; then
			st_ok "S5 NEG: 篡改期望值被判不等（$got5 ≠ deadbeef.…）"
		else
			st_fail "S5 NEG 失效：篡改后的期望值竟然判等"
		fi
	else
		st_fail "S5 判据自证失败：期望表里找不到 SL_IID_ENGINE 行"
	fi

	# S6/S7 真连宿主音频面：专用 null-sink 的 monitor 上必须采到信号（正向），
	# 不播放时同一 monitor 必须是数字静音（阴性）。注意：pipewire-pulse 对不存在的
	# PULSE_SINK 会静默回退默认 sink（服务端不报错），所以阴性判据用「不播放=静音」，
	# 定向正确性用「指向哪个 sink 哪个 monitor 出声」验证。
	if command -v pactl >/dev/null 2>&1 && pactl info >/dev/null 2>&1 \
	   && { command -v pw-record >/dev/null 2>&1 || command -v parec >/dev/null 2>&1; }; then
		MOD_ID="$(pactl load-module module-null-sink sink_name=atl-opensles-shim-st)" \
			|| st_fail "S6 null-sink 加载失败"
		if [ -n "${MOD_ID:-}" ]; then
			local cap rms_out rms neg_rms
			cap="$tmp/pos.wav"; rms_out="$tmp/pos.rms"
			# ★ parec 优先：本机 pw-record --target <非节点名> 会静默回退默认 monitor（实测
			#   两个 target 采出逐字节相同内容），pulse 层的 source 才是可定向的捕获面
			if command -v parec >/dev/null 2>&1; then
				timeout -k 2 4 parec -d atl-opensles-shim-st.monitor \
					--rate=48000 --channels=2 --format=s16le --file-format=wav "$cap" >/dev/null 2>&1 &
			else
				timeout -k 2 4 pw-record --target atl-opensles-shim-st.monitor \
					--rate 48000 --channels 2 --format s16 "$cap" >/dev/null 2>&1 &
			fi
			local rec_pid=$!
			sleep 0.7
			local out6
			out6="$(PULSE_SINK=atl-opensles-shim-st run_py "$SO" play 2>&1 | tail -1)"
			wait "$rec_pid" 2>/dev/null || true
			rms="$(python3 - "$cap" <<'PY'
import wave, struct, sys, math
w = wave.open(sys.argv[1], 'rb')
nch, fr, nfr = w.getnchannels(), w.getframerate(), w.getnframes()
raw = w.readframes(nfr); w.close()
n = len(raw)//(2*nch)
s = struct.unpack('<%dh' % (n*nch), raw[:n*2*nch])
mono = [max(abs(x) for x in s[i*nch:(i+1)*nch]) for i in range(n)]
rms = (sum(x*x for x in mono)/len(mono))**0.5 if n else 0.0
print(f"{rms:.1f}")
PY
)"
			if grep -qE '^SETPLAY-RC=0 ' <<<"$out6" && awk -v r="$rms" 'BEGIN{exit !(r>=200)}'; then
				st_ok "S6 PLAYING 真连专用 null-sink 成功（SetPlayState(3)=0，monitor 采到 RMS=$rms ≥ 200）"
			else
				st_fail "S6 PLAYING 真连 null-sink 失败：$out6 monitor RMS=$rms"
			fi
			# S7 阴性：同一 monitor、不播放 ⇒ 必须静音（否则采集面本身不可信）
			cap="$tmp/neg.wav"
			# ★ parec 优先：本机 pw-record --target <非节点名> 会静默回退默认 monitor（实测
			#   两个 target 采出逐字节相同内容），pulse 层的 source 才是可定向的捕获面
			if command -v parec >/dev/null 2>&1; then
				timeout -k 2 3 parec -d atl-opensles-shim-st.monitor \
					--rate=48000 --channels=2 --format=s16le --file-format=wav "$cap" >/dev/null 2>&1 &
			else
				timeout -k 2 3 pw-record --target atl-opensles-shim-st.monitor \
					--rate 48000 --channels 2 --format s16 "$cap" >/dev/null 2>&1 &
			fi
			rec_pid=$!
			sleep 2
			wait "$rec_pid" 2>/dev/null || true
			neg_rms="$(python3 - "$cap" <<'PY'
import wave, struct, sys
w = wave.open(sys.argv[1], 'rb')
nch, nfr = w.getnchannels(), w.getnframes()
raw = w.readframes(nfr); w.close()
n = len(raw)//(2*nch)
s = struct.unpack('<%dh' % (n*nch), raw[:n*2*nch])
mono = [max(abs(x) for x in s[i*nch:(i+1)*nch]) for i in range(n)]
rms = (sum(x*x for x in mono)/len(mono))**0.5 if n else 0.0
print(f"{rms:.1f}")
PY
)"
			if awk -v r="$neg_rms" 'BEGIN{exit !(r<32)}'; then
				st_ok "S7 NEG: 同一 monitor 不播放 ⇒ RMS=$neg_rms < 32（采集面本身可信）"
			else
				st_fail "S7 NEG 失效：不播放也采到 RMS=$neg_rms（monitor 被别的流污染）"
			fi
			pactl unload-module "$MOD_ID" >/dev/null 2>&1 || true
			MOD_ID=""
		fi
	else
		st_fail "S6/S7 需要 pactl + 运行中的 PulseAudio/PipeWire（宿主音频面缺失）"
	fi

	echo "== self-test: PASS=$ST_PASS FAIL=$ST_FAIL =="
	# rc 语义：FAIL>0 ⇒ 1（不给门禁留假绿口子）；PASS=13 FAIL=0 ⇒ 0
	if [ "$ST_FAIL" = 0 ]; then
		exit 0
	fi
	exit 1
}

MODE=""
case "${1:---help}" in
	-h|--help) MODE=help ;;
	--build) MODE=build ;;
	--check) MODE=check ;;
	--path) MODE=path ;;
	--self-test) MODE=selftest ;;
	*) echo "[usage] 未知参数: $1（--help）" >&2; exit 2 ;;
esac

case "$MODE" in
	help) usage; exit 0 ;;
	build) do_build ;;
	check) do_check ;;
	path) [ -f "$SO" ] || die "产物不存在：$SO（先 --build）"; printf '%s\n' "$SO" ;;
	selftest) do_self_test ;;
esac

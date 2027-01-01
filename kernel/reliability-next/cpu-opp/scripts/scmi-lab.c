// SPDX-License-Identifier: GPL-2.0-only
/* Disposable virt guest only. No SCMI bus, clocks, RPMh or hardware access. */
#include "scmi.inc"
#include <linux/hashtable.h>
#include <linux/interconnect-provider.h>
#include <linux/platform_device.h>

/* Replay the level vector, not firmware enumeration or its wire format. */
#include "levels.inc"

static struct perf_dom_info *scmi_perf_domain_lookup(const struct scmi_protocol_handle *h,
						     u32 id)
{
	return id < ARRAY_SIZE(domains) ? &domains[id] : ERR_PTR(-EINVAL);
}

#include "perf.inc"

static int added, failed;
static int replay_levels(const struct scmi_protocol_handle *h, struct device *dev, u32 id)
{
	int ret = scmi_dvfs_device_opps_add(h, dev, id);

	pr_info("LAB add cpu=%d domain=%u ret=%d\n", dev->id, id, ret);
	added++;
	failed += !!ret;
	return ret;
}

static unsigned long rates[2];
static unsigned int sets[2];
static int get(const struct scmi_protocol_handle *h, u32 id, unsigned long *hz, bool poll)
{
	*hz = rates[id];
	return 0;
}

static int set(const struct scmi_protocol_handle *h, u32 id, unsigned long hz, bool poll)
{
	rates[id] = hz;
	sets[id]++;
	return 0;
}

static int latency(const struct scmi_protocol_handle *h, u32 id)
{
	return 1000;
}

static int limit(const struct scmi_protocol_handle *h, u32 id, u32 *us)
{
	*us = 0;
	return 0;
}

static bool fast(const struct scmi_protocol_handle *h, u32 id)
{
	return false;
}

static const struct scmi_perf_proto_ops ops = {
	.device_opps_add = replay_levels, .freq_get = get, .freq_set = set,
	.transition_latency_get = latency, .rate_limit_get = limit,
	.fast_switch_possible = fast,
};

static const void *protocol(struct scmi_device *sdev, u8 id,
			    struct scmi_protocol_handle **handle)
{
	return &ops;
}

static int notify(const struct scmi_handle *h, u8 proto, u8 event,
		  const u32 *id, struct notifier_block *nb)
{
	return 0;
}

static const struct scmi_notify_ops notifications = {
	.event_notifier_register = notify, .event_notifier_unregister = notify,
};

static struct scmi_handle handle = {
	.devm_protocol_get = protocol, .notify_ops = &notifications,
};

static struct scmi_device sdev = {
	.dev.init_name = "lab-perf", .handle = &handle,
};

struct fabric {
	struct device dev;
	struct icc_provider provider;
	struct icc_node *src, *dst;
	int first, last;
};

static struct fabric paths[] = {
	{ .dev.init_name = "lab-gem", .first = 2, .last = 15 },
	{ .dev.init_name = "lab-mc", .first = 0, .last = 1 },
};

static unsigned int writes, votes;

static int record(struct icc_node *src, struct icc_node *dst)
{
	writes++;
	votes += !!src->peak_bw;
	return 0;
}

static int idle(struct icc_node *node, u32 *avg, u32 *peak)
{
	*avg = *peak = 0;
	return 0;
}

static struct icc_node_data *translate(const struct of_phandle_args *spec, void *priv)
{
	struct fabric *f = priv;
	struct icc_node_data *data;

	if (spec->args_count != 2 || spec->args[1] != 3 ||
	    (spec->args[0] != f->first && spec->args[0] != f->last))
		return ERR_PTR(-EINVAL);
	data = kzalloc_obj(*data);
	if (!data)
		return ERR_PTR(-ENOMEM);
	data->node = spec->args[0] == f->first ? f->src : f->dst;
	data->tag = spec->args[1];
	return data;
}

static int connect(struct fabric *f)
{
	struct icc_provider *p = &f->provider;
	int ret;

	f->dev.of_node = of_find_node_by_name(NULL, f->dev.init_name);
	if (!f->dev.of_node)
		return -ENODEV;
	p->dev = &f->dev;
	p->data = f;
	p->aggregate = icc_std_aggregate;
	p->get_bw = idle;
	p->set = record;
	p->xlate_extended = translate;
	icc_provider_init(p);
	f->src = icc_node_create_dyn();
	f->dst = icc_node_create_dyn();
	if (IS_ERR(f->src) || IS_ERR(f->dst))
		return -ENOMEM;
	if (icc_node_set_name(f->src, p, "in") || icc_node_set_name(f->dst, p, "out"))
		return -ENOMEM;
	icc_node_add(f->src, p);
	icc_node_add(f->dst, p);
	ret = icc_link_nodes(f->src, &f->dst);
	return ret ?: icc_provider_register(p);
}

static int inspect(int id, bool dt, bool preload)
{
	struct device *cpu = get_cpu_device(id ? 6 : 0);
	struct perf_dom_info *dom = &domains[id];
	unsigned int i, n = 0, bw = 0, turbo = 0;
	int ret;

	if (dt) {
		ret = dev_pm_opp_of_add_table(cpu);
		if (ret)
			return ret;
	}
	for (i = 0; i < dom->opp_count; i++) {
		unsigned long hz = dom->opp[i].perf * 1000UL;
		struct dev_pm_opp *opp;
		unsigned long a, b;

		if ((dt || preload) && hz > dom->sustained_freq_khz * 1000UL)
			continue;
		opp = dev_pm_opp_find_freq_exact(cpu, hz, true);
		if (IS_ERR(opp))
			return PTR_ERR(opp);
		a = dev_pm_opp_get_bw(opp, true, 0);
		b = dev_pm_opp_get_bw(opp, true, 1);
		n++;
		bw += !!a + !!b;
		turbo += dev_pm_opp_is_turbo(opp);
		if (dt) {
			ret = dev_pm_opp_set_opp(cpu, opp);
			pr_info("LAB vote %d %lu %lu %lu %u %u\n", id, hz, a, b,
				paths[0].src->peak_bw, paths[1].src->peak_bw);
		} else if (preload) {
			pr_info("LAB peak %d %lu %lu %lu\n", id, hz, a, b);
			ret = 0;
		} else {
			ret = dev_pm_opp_get_level(opp) == dom->opp[i].perf ? 0 : -EINVAL;
		}
		dev_pm_opp_put(opp);
		if (ret)
			return ret;
	}
	pr_info("LAB table domain=%d count=%d matched=%u turbo=%u nonzero=%u\n",
		id, dev_pm_opp_get_opp_count(cpu), n, turbo, bw);
	if (dt)
		dev_pm_opp_of_remove_table(cpu);
	return 0;
}

/* Start at the performance governor's maximum, then visit every non-turbo
 * frequency. Count actual calls to the transport separately from ICC writes.
 */
static int sweep_policy(int id)
{
	struct cpufreq_policy *p = cpufreq_cpu_get(id ? 6 : 0);
	struct perf_dom_info *dom = &domains[id];
	unsigned int start = sets[id], before = writes, i;
	struct scmi_data *priv;
	int ret = 0;

	if (!p)
		return -ENODEV;
	priv = p->driver_data;
	for (i = 0; i < dom->opp_count; i++) {
		unsigned int khz = dom->opp[i].perf;

		if (khz > dom->sustained_freq_khz)
			break;
		ret = cpufreq_driver_target(p, khz, CPUFREQ_RELATION_C);
		if (ret || p->cur != khz || rates[id] != khz * 1000UL) {
			ret = ret ?: -ERANGE;
			break;
		}
	}
	pr_info("LAB sweep domain=%d matched=%u sets=%u icc_writes=%u nr_opp=%d\n",
		id, i, sets[id] - start, writes - before, priv->nr_opp);
	cpufreq_cpu_put(p);
	return ret;
}

/* Use real driver-core deferred probing without manually retrying the client. */
static int tries;

static int client_probe(struct platform_device *pdev)
{
	int ret = scmi_cpufreq_probe(&sdev);

	pr_info("LAB probe=%d ret=%d add=%d failed=%d\n", ++tries, ret, added, failed);
	return ret;
}

static int supplier_probe(struct platform_device *pdev)
{
	return connect(&paths[pdev->id]);
}

static struct platform_driver client_driver = {
	.driver.name = "lab-client", .probe = client_probe,
};

static struct platform_driver supplier_driver = {
	.driver.name = "lab-fabric", .probe = supplier_probe,
};

static int deferred(void)
{
	struct platform_device *client, *fabric;
	int i, ret;

	ret = platform_driver_register(&client_driver);
	if (ret)
		return ret;
	ret = platform_driver_register(&supplier_driver);
	if (ret)
		return ret;
	client = platform_device_register_simple("lab-client", -1, NULL, 0);
	if (IS_ERR(client))
		return PTR_ERR(client);
	wait_for_device_probe();
	for (i = 0; i < 2; i++) {
		fabric = platform_device_register_simple("lab-fabric", i, NULL, 0);
		if (IS_ERR(fabric))
			return PTR_ERR(fabric);
		wait_for_device_probe();
		if (!device_is_bound(&fabric->dev))
			return -ENODEV;
		pr_info("LAB suppliers=%d attempts=%d bound=%d users=%d,%d\n", i + 1,
			tries, device_is_bound(&client->dev), paths[0].provider.users,
			paths[1].provider.users);
	}
	return 0;
}

static void release(struct device *dev) {}

static void masks(void)
{
	int i;

	for (i = 0; i < 8; i += 6) {
		struct cpufreq_policy *p = cpufreq_cpu_get(i);

		if (!p)
			continue;
		pr_info("LAB policy=%u related=%*pbl\n", p->cpu, cpumask_pr_args(p->related_cpus));
		cpufreq_cpu_put(p);
	}
}

static int run(const char *arm)
{
	bool preload = !strcmp(arm, "preloaded");
	bool ready = preload || !strcmp(arm, "ready");
	bool dt = !strcmp(arm, "static");
	int stage, ret, i;

	sdev.dev.release = release;
	ret = device_register(&sdev.dev);
	if (ret) {
		put_device(&sdev.dev);
		return ret;
	}
	sdev.dev.of_node = of_find_node_by_path("/lab-perf");
	if (!sdev.dev.of_node || num_online_cpus() != 8)
		return -EINVAL;
	/* No energy model in this mock. Use the real probe and registration. */
	scmi_cpufreq_driver.register_em = NULL;
	for (i = 0; i < 2; i++)
		rates[i] = domains[i].opp[0].perf * 1000UL;
	if (!strncmp(arm, "auto", 4))
		return deferred();
	for (stage = 0; stage <= 2; stage++) {
		if (stage) {
			ret = connect(&paths[stage - 1]);
			if (ret)
				return ret;
		}
		if (dt || (ready && stage < 2))
			continue;
		if (preload) {
			for (i = 0; i < 2; i++) {
				ret = dev_pm_opp_of_add_table(get_cpu_device(i ? 6 : 0));
				if (ret)
					return ret;
			}
		}
		added = 0;
		failed = 0;
		ret = scmi_cpufreq_probe(&sdev);
		pr_info("LAB stage=%d ret=%d add=%d failed=%d users=%d,%d writes=%u votes=%u\n",
			stage, ret, added, failed, paths[0].provider.users,
			paths[1].provider.users, writes, votes);
		if (!ret)
			break;
		if (stage == 2 || (ret != -ENODEV && ret != -EPROBE_DEFER))
			return ret;
	}
	for (i = 0; i < 2; i++) {
		ret = inspect(i, dt, preload);
		if (ret)
			return ret;
		if (!dt) {
			ret = sweep_policy(i);
			if (ret)
				return ret;
		}
	}
	pr_info("LAB final rates=%lu,%lu writes=%u votes=%u\n", rates[0], rates[1], writes, votes);
	return 0;
}

static int __init lab_init(void)
{
	const char *arm;
	int ret;

	if (!of_machine_is_compatible("linux,dummy-virt") ||
	    of_property_read_string(of_root, "elden,opp-lab", &arm))
		return -ENODEV;
	ret = run(arm);
	if (!ret)
		masks();
	pr_info("LAB done %s ret=%d\n", arm, ret);
	/* Retain providers and callbacks until this diskless guest powers off. */
	return 0;
}
module_init(lab_init);
MODULE_DESCRIPTION("QEMU-only SCMI OPP and interconnect readiness test");
MODULE_LICENSE("GPL");

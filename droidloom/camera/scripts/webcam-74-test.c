// SPDX-License-Identifier: GPL-3.0-or-later
// Compile against the actual release 74 adapter. No desktop, camera or daemon.
#include <assert.h>
#include "pipewire.c"

enum { NO_RATE = -1, ZERO_DENOM = -2, WRONG_TYPE = -3 };

static void mode(uint32_t subtype, uint32_t format, int size, int modifier,
                 int rate, int expected) {
    struct dlc_node n = {0};
    uint64_t data[64];
    struct spa_pod_builder b = SPA_POD_BUILDER_INIT(data, sizeof data);
    struct spa_pod_frame frame;
    spa_pod_builder_push_object(&b, &frame, SPA_TYPE_OBJECT_Format, SPA_PARAM_EnumFormat);
    spa_pod_builder_add(&b, SPA_FORMAT_mediaType, SPA_POD_Id(SPA_MEDIA_TYPE_video),
                       SPA_FORMAT_mediaSubtype, SPA_POD_Id(subtype), 0);
    if (subtype == SPA_MEDIA_SUBTYPE_raw)
        spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_format, SPA_POD_Id(format), 0);
    if (size) spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_size,
                                 SPA_POD_Rectangle(&SPA_RECTANGLE(640, 480)), 0);
    if (modifier) spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_modifier, SPA_POD_Long(0), 0);
    if (rate >= 0) spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_framerate,
                                      SPA_POD_Fraction(&SPA_FRACTION(rate, 1)), 0);
    if (rate == ZERO_DENOM) spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_framerate,
                                               SPA_POD_Fraction(&SPA_FRACTION(30, 0)), 0);
    if (rate == WRONG_TYPE) spa_pod_builder_add(&b, SPA_FORMAT_VIDEO_framerate, SPA_POD_Int(30), 0);
    const struct spa_pod *pod = spa_pod_builder_pop(&b, &frame);
    assert(pod != NULL);
    node_events.param(&n, 1, SPA_PARAM_EnumFormat, 0, 1, pod);
    assert(n.n_modes == (expected != 0));
    if (expected) {
        assert(n.modes->width == 640 && n.modes->height == 480);
        assert(n.modes->fps_num == (uint32_t)expected && n.modes->fps_den == 1);
    }
    free(n.modes);
}

int main(int argc, char **argv) {
    assert(argc == 2);
    int rate_patch = !strcmp(argv[1], "rate") || !strcmp(argv[1], "both");
    int location_patch = !strcmp(argv[1], "location") || !strcmp(argv[1], "both");
    assert(rate_patch || location_patch || !strcmp(argv[1], "upstream"));
    uint32_t raw = SPA_MEDIA_SUBTYPE_raw, mj = SPA_MEDIA_SUBTYPE_mjpg;
    uint32_t formats[] = { SPA_VIDEO_FORMAT_RGBA, SPA_VIDEO_FORMAT_RGBx,
                           SPA_VIDEO_FORMAT_BGRA, SPA_VIDEO_FORMAT_BGRx };
    for (size_t i = 0; i < SPA_N_ELEMENTS(formats); i++)
        mode(raw, formats[i], 1, 0, NO_RATE, rate_patch ? 30 : 0);
    mode(raw, formats[0], 1, 0, 24, 24);
    mode(raw, formats[0], 1, 0, 0, 0);
    mode(raw, formats[0], 1, 0, ZERO_DENOM, 0);
    mode(raw, formats[0], 1, 0, WRONG_TYPE, 0);
    mode(raw, formats[0], 0, 0, NO_RATE, 0);
    mode(raw, formats[0], 1, 1, NO_RATE, 0);
    mode(raw, SPA_VIDEO_FORMAT_UNKNOWN, 1, 0, NO_RATE, 0);
    mode(mj, 0, 1, 0, NO_RATE, 0);
    mode(mj, 0, 1, 0, 25, 25);

    struct dlc_node n = {0};
    struct pw_node_info info = {0};
    assert((node_events.info != NULL) == location_patch);
    if (node_events.info) {
        node_events.info(&n, &info);
        assert(!n.location);
        char location[] = "back";
        struct spa_dict_item item = SPA_DICT_ITEM_INIT("api.libcamera.location", location);
        struct spa_dict props = SPA_DICT_INIT(&item, 1);
        info.props = &SPA_DICT_INIT(NULL, 0);
        node_events.info(&n, &info);
        assert(!n.location);
        info.props = &props;
        node_events.info(&n, &info);
        location[0] = 'X'; // the callback must own a copy
        assert(n.location && !strcmp(n.location, "back"));
        item.value = "front";
        node_events.info(&n, &info);
        assert(!strcmp(n.location, "back")); // existing location takes precedence
        free(n.location);
        n.location = strdup("external"); // already set by registry_global()
        node_events.info(&n, &info);
        assert(!strcmp(n.location, "external"));
        free(n.location);
    }
    printf("stage=%s raw_without_rate=%d/4 info_callback=%d controls=9 PASS\n",
           argv[1], rate_patch ? 4 : 0, location_patch);
}

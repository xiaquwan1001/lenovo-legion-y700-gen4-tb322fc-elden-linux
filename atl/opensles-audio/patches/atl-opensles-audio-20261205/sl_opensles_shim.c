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
 *   src/OpenSLES_IID.cpp 表项逐条抄录（痕迹见 out/atl-t107-20261205/provenance/）。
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
	if (!pBuffer || size == 0) return SL_RESULT_PARAMETER_INVALID;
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

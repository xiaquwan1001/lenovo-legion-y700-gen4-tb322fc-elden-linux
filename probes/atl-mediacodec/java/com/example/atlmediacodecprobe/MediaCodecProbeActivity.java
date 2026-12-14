package com.example.atlmediacodecprobe;

import android.app.Activity;
import android.media.MediaCodec;
import android.media.MediaFormat;
import android.os.Bundle;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import java.nio.ByteBuffer;

/**
 * MediaCodec 解码可见性探针（T105 决策④ 的判据载体）。
 *
 * 它只做一件事：把一段 1 帧的 H.264 裸流喂给 ATL 的 Java MediaCodec（android_media_MediaCodec.c
 * = libav 软解），量「从 start() 到第一帧出 buffer」的毫秒数，并把该帧 releaseOutputBuffer(render=true)
 * 贴到 SurfaceView 上 —— 贴没贴上由外部抓窗口像素判（本类只打标记，不自己给自己发结论）。
 *
 * 同一份源码编出三种变体，差别只有 ProbeData 的两个常量：
 *   DECODE=true,  FLIP=true  = 真解码 + flip（decode 臂，探针绕开 ATL 忽略 offset/size 的那条路径）
 *   DECODE=false             = 只建 SurfaceView、不碰 MediaCodec（阴性对照臂；它必须「没有首帧 +
 *                              窗口空白」，否则判据没有牙）
 *   DECODE=true,  FLIP=false = AOSP 惯用写法（put 后不 flip、queueInputBuffer(idx,0,len,…)）；
 *                              ATL 未修 queueInputBuffer 时它必须解不出帧（aosp 臂 = 上游 bug 的阴性对照）
 *
 * 标记（外部夹具按行解析，前缀固定 "PROBE "）：
 *   PROBE onCreate decode=...
 *   PROBE content_view_set
 *   PROBE surface_created / PROBE surface_valid=...
 *   PROBE stream_bytes=N
 *   PROBE codec_created / PROBE codec_started
 *   PROBE queued bytes=N
 *   PROBE first_frame_ms=N size=M          ← 单帧解码+出队耗时（t0 在 codec.start() 之后取；
 *                                            不含 App 启动 / Surface attach ⇒ **不是首帧时延**）
 *   PROBE rendered frame#N
 *   PROBE FAIL <reason>                    ← 没拿到首帧时的显式失败行
 *   PROBE done frames=N
 */
public class MediaCodecProbeActivity extends Activity implements SurfaceHolder.Callback {

	private SurfaceView mSurfaceView;
	private boolean mStarted = false;

	private static void p(String s) {
		System.out.println("PROBE " + s);
		System.out.flush();
	}

	@Override
	protected void onCreate(Bundle savedInstanceState) {
		super.onCreate(savedInstanceState);
		p("onCreate decode=" + ProbeData.DECODE);
		mSurfaceView = new SurfaceView(this);
		setContentView(mSurfaceView);
		p("content_view_set");
		mSurfaceView.getHolder().addCallback(this);
	}

	@Override
	public void surfaceCreated(SurfaceHolder holder) {
		p("surface_created");
		if (mStarted)
			return;
		mStarted = true;
		final Surface surface = holder.getSurface();
		p("surface_valid=" + (surface != null && surface.isValid()));
		Thread t = new Thread(new Runnable() {
			@Override
			public void run() {
				decodeOn(surface);
			}
		});
		t.setDaemon(true);
		t.start();
	}

	@Override
	public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
		p("surface_changed " + width + "x" + height);
	}

	@Override
	public void surfaceDestroyed(SurfaceHolder holder) {
		p("surface_destroyed");
	}

	private void decodeOn(Surface surface) {
		if (!ProbeData.DECODE) {
			p("mode=no-decode (negative control): MediaCodec not called, no frame expected");
			return;
		}
		try {
			p("mode=decode begin");
			byte[] stream = b64decode(ProbeData.STREAM_B64);
			p("stream_bytes=" + stream.length);

			MediaCodec codec = MediaCodec.createByCodecName(ProbeData.CODEC_NAME);
			p("codec_created");
			MediaFormat format = new MediaFormat();
			format.setInteger("max-input-size", stream.length + 4096);
			codec.configure(format, surface, null, 0);
			p("codec_configured");
			codec.start();
			p("codec_started");

			long t0 = System.nanoTime();
			long deadline = t0 + 20000000000L; /* 20 s：足够，且远小于夹具的 60 s 收尸线 */
			int inIndex = -1;
			while (System.nanoTime() < deadline) {
				inIndex = codec.dequeueInputBuffer(0);
				if (inIndex >= 0)
					break;
				Thread.sleep(5);
			}
			if (inIndex < 0) {
				p("FAIL no_input_buffer_in_20s");
				return;
			}
			ByteBuffer input = codec.getInputBuffer(inIndex);
			input.clear();
			input.put(stream);
			// ATL 的 queueInputBuffer 忽略 (offset, size) 实参，native 侧按 buffer 的 position/limit 取
			// 「从 position 起、剩余 limit-position 字节」当码流（util.c: get_nio_buffer/get_nio_buffer_size）。
			// 不 flip ⇒ libav 收到的是数据之后的零填充（实测：`No start code is found` + send_packet
			// 返回 AVERROR_INVALIDDATA）；flip 后与 AOSP 语义（从 offset=0 读 size 字节）等价。
			// FLIP=false 变体（aosp 臂）故意保留不 flip 的 AOSP 惯用写法，用来判 ATL 的这条 bug。
			if (ProbeData.FLIP)
				input.flip();
			codec.queueInputBuffer(inIndex, 0, stream.length, 0, 0);
			p("queued bytes=" + stream.length);

			MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
			long firstFrameMs = -1;
			int frames = 0;
			while (System.nanoTime() < deadline) {
				int outIndex = codec.dequeueOutputBuffer(info, 0);
				if (outIndex >= 0) {
					if (firstFrameMs < 0) {
						firstFrameMs = (System.nanoTime() - t0) / 1000000L;
						p("first_frame_ms=" + firstFrameMs + " size=" + info.size);
					}
					codec.releaseOutputBuffer(outIndex, true);
					frames++;
					p("rendered frame#" + frames);
					break;
				}
				Thread.sleep(5);
			}
			if (firstFrameMs < 0) {
				p("FAIL no_frame_in_20s");
				return;
			}
			/* 把已贴上的那一帧留在窗口里，让外部抓像素（外部在 t≈8/14/20 s 各抓一次） */
			Thread.sleep(15000);
			p("done frames=" + frames);
		} catch (Throwable e) {
			p("FAIL exception " + e);
			e.printStackTrace(System.out);
		}
	}

	/* 手写 base64：不依赖 java.util.Base64（各档 art 是否带它不在本探针要验的面上）。 */
	private static byte[] b64decode(String s) {
		final String alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
		int n = s.length();
		int pad = 0;
		while (pad < 2 && n > 0 && s.charAt(n - 1 - pad) == '=')
			pad++;
		byte[] out = new byte[n / 4 * 3 - pad];
		int oi = 0;
		for (int i = 0; i + 3 < n; i += 4) {
			int v = 0;
			for (int k = 0; k < 4; k++) {
				int c = s.charAt(i + k);
				int d = c == '=' ? 0 : alphabet.indexOf(c);
				if (d < 0)
					throw new IllegalArgumentException("bad base64 char: " + c);
				v = (v << 6) | d;
			}
			if (oi < out.length)
				out[oi++] = (byte) ((v >> 16) & 0xff);
			if (oi < out.length)
				out[oi++] = (byte) ((v >> 8) & 0xff);
			if (oi < out.length)
				out[oi++] = (byte) (v & 0xff);
		}
		return out;
	}
}

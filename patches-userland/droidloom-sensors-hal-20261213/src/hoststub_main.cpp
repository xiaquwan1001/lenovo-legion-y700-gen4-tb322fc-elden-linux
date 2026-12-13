// hoststub_main.cpp — droidloom cell 的 AIDL Sensors HAL（V3，宿主桩版）
//
// 与参考实现版的区别（探针第二迭代）：
//   1. 传感器列表**不写死**：先从宿主桩（目录投影里的 AF_UNIX socket）拿到 SENSOR 行，
//      **拿不到就退出**（T131 的硬设计约束）⇒ 停桩 ⇒ 服务不注册 ⇒ devInitCheck 回 -19。
//   2. 事件数据来自宿主桩的 EVENT 行（accel = libssc 原始三轴；light/prox = iio-sensor-proxy 属性）。
//   3. 时间戳用 **cell 自己的** CLOCK_BOOTTIME（宿主与 cell 可能各自有时间命名空间，不跨界沿用）。
//
// 探针协议（行文本；非 droidloom 上游契约）见 host-stub/droidloom-sensors-stub.py 头注释。
#include <aidl/android/hardware/sensors/BnSensors.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <fmq/AidlMessageQueue.h>
#include <log/log.h>

#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#include <atomic>
#include <cerrno>
#include <chrono>
#include <ctime>
#include <memory>
#include <cstring>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

using aidl::android::hardware::common::fmq::MQDescriptor;
using aidl::android::hardware::common::fmq::SynchronizedReadWrite;
using aidl::android::hardware::sensors::BnSensors;
using aidl::android::hardware::sensors::Event;
using aidl::android::hardware::sensors::ISensors;
using aidl::android::hardware::sensors::ISensorsCallback;
using aidl::android::hardware::sensors::SensorInfo;
using aidl::android::hardware::sensors::SensorType;
using ::android::AidlMessageQueue;
using ::android::hardware::EventFlag;
using ::ndk::ScopedAStatus;

namespace {

constexpr char kSocketPath[] = "/droidloom/sensors/sensors.sock";
constexpr int kConnectAttempts = 30;
constexpr int kConnectDelayMs = 2000;

struct StubSensor {
    int32_t handle = 0;
    int32_t type = 0;
    int64_t minDelayUs = 200000;
    int64_t maxDelayUs = 20000000;
    float maxRange = 1.0f;
    float resolution = 0.001f;
    float power = 0.1f;
    int32_t flags = 0;
    std::string name;
};

class SensorsHostStub : public BnSensors {
  public:
    SensorsHostStub() = default;
    ~SensorsHostStub() override {
        mRunning = false;
        if (mSock >= 0) ::shutdown(mSock, SHUT_RDWR);
        if (mReader.joinable()) mReader.join();
        if (mEventQueueFlag != nullptr) EventFlag::deleteEventFlag(&mEventQueueFlag);
    }

    // ---- ISensors ----
    ScopedAStatus getSensorsList(std::vector<SensorInfo>* out) override {
        for (const auto& s : mSensors) {
            SensorInfo info;
            info.sensorHandle = s.handle;
            info.name = s.name;
            info.vendor = "Droidloom";
            info.version = 1;
            info.type = static_cast<SensorType>(s.type);
            info.maxRange = s.maxRange;
            info.resolution = s.resolution;
            info.power = s.power;
            info.minDelayUs = s.minDelayUs;
            info.maxDelayUs = s.maxDelayUs;
            info.fifoMaxEventCount = 0;
            info.fifoReservedEventCount = 0;
            info.flags = s.flags;
            info.requiredPermission = "";
            out->push_back(info);
        }
        return ScopedAStatus::ok();
    }

    ScopedAStatus initialize(const MQDescriptor<Event, SynchronizedReadWrite>& eventQueue,
                             const MQDescriptor<int32_t, SynchronizedReadWrite>& wakeLock,
                             const std::shared_ptr<ISensorsCallback>& callback) override {
        // T131 阴性对照（N1）的落点：**没有宿主列表就让 initialize 失败** ⇒ SensorDevice init
        // 拿不到传感器 ⇒ devInitCheck = -19。注意不能改成「不 addService」：框架侧
        // ISensors::getService() 是 waitForService（无超时），服务不注册会把 system_server 卡在开机
        // （实测 2026-12-13 r94 第一次 N1：zygote 反复重启、cell 永远 booting）。
        mSensors.clear();
        if (!connectAndReadList(3 /*attempts*/, 1000 /*delayMs*/)) {
            ALOGE("宿主桩不可用（%s），initialize 失败 ⇒ devInitCheck 将为 -19", kSocketPath);
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        }
        std::lock_guard<std::mutex> lock(mWriteLock);
        mCallback = callback;
        if (!mEventQueue) {
            mEventQueue = std::make_unique<AidlMessageQueue<Event, SynchronizedReadWrite>>(
                    eventQueue, true /* resetPointers */);
        }
        deleteEventFlagLocked();
        if (EventFlag::createEventFlag(mEventQueue->getEventFlagWord(), &mEventQueueFlag) !=
            ::android::OK) {
            ALOGE("初始化失败：EventFlag::createEventFlag");
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        }
        // 唤醒锁 FMQ：本探针的传感器都非 wake-up，按协议只需要“存在”，不做读取。
        (void)wakeLock;  // 本探针无 wake-up 传感器，不做唤醒锁队列读取
        ALOGI("初始化完成：%zu 个桩传感器，事件队列就绪", mSensors.size());
        mRunning = true;
        mReader = std::thread(&SensorsHostStub::readLoop, this);
        return ScopedAStatus::ok();
    }

    ScopedAStatus activate(int32_t handle, bool enabled) override {
        if (!hasSensor(handle)) return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        return sendCommand("ACTIVATE " + std::to_string(handle) + (enabled ? " 1" : " 0"));
    }

    ScopedAStatus batch(int32_t handle, int64_t samplingPeriodNs,
                        int64_t /*maxReportLatencyNs*/) override {
        if (!hasSensor(handle)) return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        return sendCommand("BATCH " + std::to_string(handle) + " " +
                           std::to_string(samplingPeriodNs));
    }

    ScopedAStatus flush(int32_t handle) override {
        (void)handle;
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }

    ScopedAStatus configDirectReport(int32_t, int32_t, ISensors::RateLevel,
                                     int32_t* ret) override {
        *ret = EX_UNSUPPORTED_OPERATION;
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }

    ScopedAStatus registerDirectChannel(const ISensors::SharedMemInfo&, int32_t* ret) override {
        *ret = EX_UNSUPPORTED_OPERATION;
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }

    ScopedAStatus unregisterDirectChannel(int32_t) override {
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }

    ScopedAStatus injectSensorData(const Event&) override {
        return ScopedAStatus::fromExceptionCode(EX_UNSUPPORTED_OPERATION);
    }

    ScopedAStatus setOperationMode(ISensors::OperationMode) override {
        return ScopedAStatus::ok();
    }

  private:
    bool hasSensor(int32_t handle) const {
        for (const auto& s : mSensors) {
            if (s.handle == handle) return true;
        }
        return false;
    }

    void deleteEventFlagLocked() {
        if (mEventQueueFlag != nullptr) {
            EventFlag::deleteEventFlag(&mEventQueueFlag);
            mEventQueueFlag = nullptr;
        }
    }

    ScopedAStatus sendCommand(const std::string& cmd) {
        std::lock_guard<std::mutex> lock(mSockLock);
        if (mSock < 0) return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        std::string line = cmd + "\n";
        ssize_t n = ::send(mSock, line.data(), line.size(), MSG_NOSIGNAL);
        if (n != static_cast<ssize_t>(line.size())) {
            ALOGE("下发 %s 失败: %s", cmd.c_str(), strerror(errno));
            return ScopedAStatus::fromExceptionCode(EX_ILLEGAL_ARGUMENT);
        }
        return ScopedAStatus::ok();
    }

    // 阻塞读一行（\n 结尾）；返回 false = 连接断开
    bool readLine(std::string* out, int timeoutMs) {
        while (true) {
            auto pos = mReadBuf.find('\n');
            if (pos != std::string::npos) {
                out->assign(mReadBuf, 0, pos);
                mReadBuf.erase(0, pos + 1);
                return true;
            }
            fd_set fds;
            FD_ZERO(&fds);
            FD_SET(mSock, &fds);
            timeval tv{timeoutMs / 1000, (timeoutMs % 1000) * 1000};
            int r = ::select(mSock + 1, &fds, nullptr, nullptr, &tv);
            if (r <= 0) return false;
            char buf[4096];
            ssize_t n = ::recv(mSock, buf, sizeof(buf), 0);
            if (n <= 0) return false;
            mReadBuf.append(buf, static_cast<size_t>(n));
        }
    }

    void readLoop() {
        int64_t count = 0;
        while (mRunning) {
            std::string line;
            if (!readLine(&line, 1000)) {
                if (!mRunning) break;
                continue;
            }
            std::istringstream iss(line);
            std::string kind;
            iss >> kind;
            if (kind != "EVENT") continue;
            int32_t handle = 0, type = 0, nvalues = 0;
            int64_t hostTs = 0;
            iss >> handle >> type >> hostTs >> nvalues;
            Event ev;
            ev.sensorHandle = handle;
            ev.sensorType = static_cast<SensorType>(type);
            // 用 cell 自己的 BOOTTIME（宿主/cell 可能各有时间命名空间，不跨界沿用宿主 ts）
            timespec ts{};
            clock_gettime(CLOCK_BOOTTIME, &ts);
            ev.timestamp = static_cast<int64_t>(ts.tv_sec) * 1000000000LL + ts.tv_nsec;
            if (type == static_cast<int32_t>(SensorType::ACCELEROMETER) && nvalues >= 3) {
                float x = 0, y = 0, z = 0;
                iss >> x >> y >> z;
                Event::EventPayload::Vec3 v = {.x = x, .y = y, .z = z};
                ev.payload.set<Event::EventPayload::Tag::vec3>(v);
            } else if (nvalues >= 1) {
                float v0 = 0;
                iss >> v0;
                ev.payload.set<Event::EventPayload::Tag::scalar>(v0);
            } else {
                continue;
            }
            writeEvent(ev);
            if ((++count % 50) == 1) {
                ALOGD("已转发 %lld 个事件（handle=%d type=%d）",
                      static_cast<long long>(count), handle, type);
            }
        }
    }

    void writeEvent(const Event& ev) {
        std::lock_guard<std::mutex> lock(mWriteLock);
        if (!mEventQueue || mEventQueueFlag == nullptr) return;
        if (!mEventQueue->write(&ev)) {
            ALOGW("事件队列满，丢弃 1 个事件");
            return;
        }
        mEventQueueFlag->wake(static_cast<uint32_t>(
                ISensors::EVENT_QUEUE_FLAG_BITS_READ_AND_PROCESS));
    }

  public:
    // main() 用：连桩 + 收列表（拿不到就返回 false）
    bool connectAndReadList(int attempts = kConnectAttempts, int delayMs = kConnectDelayMs) {
        for (int attempt = 1; attempt <= attempts; ++attempt) {
            int fd = ::socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
            if (fd < 0) return false;
            sockaddr_un addr{};
            addr.sun_family = AF_UNIX;
            std::strncpy(addr.sun_path, kSocketPath, sizeof(addr.sun_path) - 1);
            if (::connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == 0) {
                mSock = fd;
                mReadBuf.clear();
                std::string line = "HELLO 1\n";
                ::send(mSock, line.data(), line.size(), MSG_NOSIGNAL);
                while (readLine(&line, 3000)) {
                    if (line == "LIST-END") break;
                    std::istringstream iss(line);
                    std::string kind;
                    iss >> kind;
                    if (kind != "SENSOR") continue;
                    StubSensor s;
                    int32_t flags = 0;
                    iss >> s.handle >> s.type >> s.minDelayUs >> s.maxDelayUs >> s.maxRange >>
                            s.resolution >> s.power >> flags;
                    std::getline(iss, s.name);
                    if (!s.name.empty() && s.name[0] == ' ') s.name.erase(0, 1);
                    s.flags = flags;
                    mSensors.push_back(s);
                }
                if (!mSensors.empty()) {
                    ALOGI("从宿主桩拿到 %zu 个传感器（socket=%s）", mSensors.size(), kSocketPath);
                    return true;
                }
                ALOGW("宿主桩没给出传感器列表，关闭重试");
                ::close(mSock);
                mSock = -1;
            } else {
                ::close(fd);
                if (attempt == 1 || attempt % 5 == 0) {
                    ALOGW("连不上宿主桩 %s（第 %d/%d 次，%d ms 后重试）: %s", kSocketPath, attempt,
                          attempts, delayMs, strerror(errno));
                }
            }
            std::this_thread::sleep_for(std::chrono::milliseconds(delayMs));
        }
        return false;
    }

  private:
    std::vector<StubSensor> mSensors;
    int mSock = -1;
    std::string mReadBuf;
    std::mutex mSockLock;
    std::mutex mWriteLock;
    std::unique_ptr<AidlMessageQueue<Event, SynchronizedReadWrite>> mEventQueue;
    std::unique_ptr<AidlMessageQueue<int32_t, SynchronizedReadWrite>> mWakeLockQueue;
    EventFlag* mEventQueueFlag = nullptr;
    std::shared_ptr<ISensorsCallback> mCallback;
    std::thread mReader;
    std::atomic<bool> mRunning{false};
};

}  // namespace

int main() {
    ABinderProcess_setThreadPoolMaxThreadCount(0);

    auto hal = ndk::SharedRefBase::make<SensorsHostStub>();
    // 服务必须**先注册**：框架侧 ISensors::getService() = waitForService（无超时），
    // 不注册会把 system_server 卡在开机。N1 的落点在 initialize()（拿不到宿主列表即失败）。
    const std::string name = std::string() + ISensors::descriptor + "/default";
    binder_status_t status = AServiceManager_addService(hal->asBinder().get(), name.c_str());
    if (status != STATUS_OK) {
        ALOGE("addService(%s) 失败: %d", name.c_str(), status);
        return 1;
    }
    ALOGI("已注册 %s", name.c_str());
    ABinderProcess_joinThreadPool();
    return 0;
}

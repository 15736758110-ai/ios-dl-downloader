import Foundation

// 下载器全局配置。对应 PS4 端 config.h 的可调项。
enum DownloadConfig {
    // 单任务内部分片路数：PS4 实测 8 路稳定、10 路触顶；iOS 网络栈保守取 6 路起步。
    static let laneCount = 6

    // 一次只下一个文件，其余排队串行（对应 PS4 DL_WORKERS=1）。
    static let workerCount = 1

    // 卡死看门狗：下载中连续多少秒无进度更新，判超时并回排队续传。
    static let stallSeconds: Int64 = 300

    // 单路出错后 lane 级重连重试次数（不含首次）。
    static let laneMaxRetry = 2

    // 串行兜底最大重试次数。
    static let serialMaxRetry = 3

    // 分片读写缓冲（字节）。
    static let bufferSize = 64 * 1024

    // 哈希分块缓冲（字节）。
    static let hashBufferSize = 128 * 1024

    // 限速档位（字节/秒）；0 = 不限速。
    static let rateOptions: [Int64] = [0, 1_048_576, 2_097_152, 5_242_880]

    // 连接/读取超时（秒）。
    static let connectTimeout: TimeInterval = 15
    static let readTimeout: TimeInterval = 30
}

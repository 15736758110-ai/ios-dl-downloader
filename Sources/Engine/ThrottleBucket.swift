import Foundation

// 限速令牌桶。对应 PS4 端 throttle_consume。
// 并发各路共享同一额度池，池余额只由全局时间决定，不会因并发叠加超额。
// 限速为 0 时直接放行；令牌不足时锁外等待，醒来重新按经过时长补令牌再扣，
// 不把当前块免单放行（避免多路各自睡一会放一块把额度叠加上去）。
final class ThrottleBucket {
    private var bps: Int64 = 0
    private var tokens: Double = 0
    private var last: UInt64 = 0
    private let lock = NSLock()

    private(set) var waitN: UInt64 = 0
    private(set) var waitUs: UInt64 = 0

    func setRate(_ bps: Int64) {
        lock.lock()
        self.bps = max(0, bps)
        tokens = 0
        last = 0
        waitN = 0
        waitUs = 0
        lock.unlock()
    }

    func currentBps() -> Int64 {
        lock.lock()
        defer { lock.unlock() }
        return bps
    }

    private func nowUs() -> UInt64 {
        UInt64(Date().timeIntervalSince1970 * 1_000_000)
    }

    func consume(_ bytes: Int) {
        if bytes <= 0 { return }
        lock.lock()
        let rate = bps
        lock.unlock()
        if rate <= 0 { return }

        let want = Double(bytes)
        lock.lock()
        while true {
            let now = nowUs()
            if last == 0 { last = now }
            let elapsed = Double(now - last) / 1_000_000.0
            tokens += Double(rate) * elapsed
            if tokens > Double(rate) { tokens = Double(rate) }
            last = now

            if tokens >= want {
                tokens -= want
                lock.unlock()
                return
            }

            let need = want - tokens
            var waitUs = UInt64(need / Double(rate) * 1_000_000.0)
            lock.unlock()
            if waitUs == 0 { waitUs = 1 }
            let capped = min(waitUs, 1_000_000)
            usleep(useconds_t(capped))

            lock.lock()
            self.waitN += 1
            self.waitUs += waitUs
        }
    }
}

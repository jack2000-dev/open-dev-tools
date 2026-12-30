import Darwin
import SwiftUI

@MainActor
final class NetworkProofMonitor: ObservableObject {
    let pid: Int32 = getpid()

    @Published private(set) var inetSocketCount: Int = 0
    @Published private(set) var peakInetSockets: Int = 0
    @Published private(set) var totalFdCount: Int = 0
    @Published private(set) var lastChecked: Date = Date()

    private var pollTask: Task<Void, Never>?

    init() {
        refresh(forceTimestamp: true)
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, let self else { break }
                self.refresh(forceTimestamp: false)
            }
        }
    }

    deinit {
        pollTask?.cancel()
    }

    func refresh(forceTimestamp: Bool = false) {
        let bufSize = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard bufSize > 0 else {
            if inetSocketCount != 0 { inetSocketCount = 0 }
            if totalFdCount != 0 { totalFdCount = 0 }
            if forceTimestamp { lastChecked = Date() }
            return
        }

        let stride = MemoryLayout<proc_fdinfo>.stride
        let estimatedCount = Int(bufSize) / stride
        let capacity = max(estimatedCount + 8, 16)
        var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: capacity)
        let byteSize = Int32(capacity * stride)
        let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, byteSize)
        let actualCount = used > 0 ? Int(used) / stride : 0

        var inetCount = 0
        for i in 0..<actualCount {
            if fds[i].proc_fdtype == PROX_FDTYPE_SOCKET {
                var si = socket_fdinfo()
                let siSize = Int32(MemoryLayout<socket_fdinfo>.size)
                let res = proc_pidfdinfo(pid, fds[i].proc_fd, PROC_PIDFDSOCKETINFO, &si, siSize)
                if res == siSize {
                    let family = si.psi.soi_family
                    if family == AF_INET || family == AF_INET6 {
                        inetCount += 1
                    }
                }
            }
        }

        // Only publish when values actually change to avoid background SwiftUI redraws during animations
        if inetCount != inetSocketCount {
            inetSocketCount = inetCount
        }
        if inetCount > peakInetSockets {
            peakInetSockets = inetCount
        }
        if actualCount != totalFdCount {
            totalFdCount = actualCount
        }
        if forceTimestamp {
            lastChecked = Date()
        }
    }
}

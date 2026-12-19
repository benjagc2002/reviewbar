import Foundation

/// Pure state machine governing the island's auto-dismiss countdown and hover pause behavior.
struct IslandAutoDismissLogic: Equatable, Sendable {
    static let defaultDuration: TimeInterval = 8.0
    static let demoDuration: TimeInterval = 10.0

    let defaultDuration: TimeInterval
    let minimumResumeDuration: TimeInterval

    private(set) var isActive: Bool = false
    private(set) var isHovered: Bool = false
    private(set) var remainingTime: TimeInterval = 0
    private(set) var countdownStartedAt: Date?

    init(
        defaultDuration: TimeInterval = IslandAutoDismissLogic.defaultDuration,
        minimumResumeDuration: TimeInterval = 1.5
    ) {
        self.defaultDuration = max(0, defaultDuration)
        self.minimumResumeDuration = max(0, minimumResumeDuration)
    }

    mutating func start(duration: TimeInterval? = nil, at now: Date) {
        let effectiveDuration = max(0, duration ?? defaultDuration)
        isActive = true
        remainingTime = effectiveDuration
        countdownStartedAt = isHovered ? nil : now
    }

    mutating func setHovered(_ hovered: Bool, at now: Date) {
        guard isActive else {
            isHovered = hovered
            return
        }
        guard hovered != isHovered else { return }

        if hovered {
            if let started = countdownStartedAt {
                let elapsed = max(0, now.timeIntervalSince(started))
                remainingTime = max(0, remainingTime - elapsed)
            }
            countdownStartedAt = nil
            isHovered = true
        } else {
            isHovered = false
            remainingTime = max(remainingTime, minimumResumeDuration)
            countdownStartedAt = now
        }
    }

    mutating func dismiss() {
        isActive = false
        isHovered = false
        remainingTime = 0
        countdownStartedAt = nil
    }

    /// Seconds remaining until auto-dismiss, or `nil` when inactive or paused by hover.
    func timeUntilDismiss(at now: Date) -> TimeInterval? {
        guard isActive, !isHovered else { return nil }
        guard let started = countdownStartedAt else { return remainingTime }
        let elapsed = max(0, now.timeIntervalSince(started))
        return max(0, remainingTime - elapsed)
    }

    func shouldDismiss(at now: Date) -> Bool {
        guard let remaining = timeUntilDismiss(at: now) else { return false }
        return remaining <= 0
    }
}

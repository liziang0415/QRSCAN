import Foundation
import Combine

@MainActor
final class UpdateChecker: ObservableObject {
    enum Status: Equatable {
        case idle, checking, current, unavailable, invalid, skipped, later
    }

    private enum Key {
        static let automatic = "updates.daily"
        static let previews = "updates.preview"
        static let success = "updates.success"
        static let attempt = "updates.attempt"
        static let skipped = "updates.skipped"
    }

    @Published private(set) var automatic: Bool
    @Published private(set) var previews: Bool
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var notice: UpdateNotice?
    @Published private(set) var status: Status = .idle

    let feed: UpdateFeed
    let previewBuild: Bool
    private let defaults: UserDefaults
    private let fetch: @Sendable () async throws -> Data
    private var schedule: Task<Void, Never>?
    private var request: Task<Void, Never>?
    private var manual = false

    init(defaults: UserDefaults = .standard, feed: UpdateFeed = .installed,
         previewBuild: Bool = Bundle.main.infoDictionary?["QRUpdateChannel"] as? String == "preview",
         fetch: @escaping @Sendable () async throws -> Data = { try await UpdateFeed.fetch() }) {
        self.defaults = defaults
        self.feed = feed
        self.fetch = fetch
        self.previewBuild = previewBuild
        automatic = defaults.bool(forKey: Key.automatic)
        previews = defaults.object(forKey: Key.previews) as? Bool ?? previewBuild
        lastSuccess = defaults.object(forKey: Key.success) as? Date
    }

    deinit {
        schedule?.cancel()
        request?.cancel()
    }

    func setAutomatic(_ enabled: Bool) {
        automatic = enabled
        defaults.set(enabled, forKey: Key.automatic)
        if !enabled && !manual { cancelRequest() }
        scheduleIfNeeded()
    }

    func setPreviews(_ enabled: Bool) {
        cancelRequest()
        previews = enabled
        defaults.set(enabled, forKey: Key.previews)
        notice = nil
        status = .idle
        scheduleIfNeeded()
    }

    private func cancelRequest() {
        request?.cancel()
        request = nil
        if status == .checking { status = .idle }
    }

    func scheduleIfNeeded() {
        schedule?.cancel()
        guard automatic, request == nil else { return }
        let previous = defaults.object(forKey: Key.attempt) as? Date
        let wait = min(86400, max(0, previous?.addingTimeInterval(86400).timeIntervalSinceNow ?? 0))
        schedule = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(wait), clock: .continuous) }
            catch { return }
            guard !Task.isCancelled, self?.automatic == true else { return }
            self?.check(manually: false)
        }
    }

    func check(manually: Bool = true) {
        guard manually || automatic else { return }
        if request != nil {
            if manually { manual = true }
            return
        }
        schedule?.cancel()
        manual = manually
        status = .checking
        defaults.set(Date(), forKey: Key.attempt)
        request = Task { [weak self, feed, previews, fetch] in
            do {
                let data = try await fetch()
                let result = try feed.latest(in: data, previews: previews)
                guard let self, !Task.isCancelled else { return }
                let date = Date()
                self.lastSuccess = date
                self.defaults.set(date, forKey: Key.success)
                let skipped = result?.build == self.defaults.integer(forKey: Key.skipped)
                self.notice = skipped && !self.manual ? nil : result
                self.status = result == nil && self.manual ? .current : .idle
            } catch {
                guard let self, !Task.isCancelled else { return }
                let invalid = (error as? UpdateFeed.Failure) == .invalid
                if invalid || self.manual { self.notice = nil }
                if self.manual {
                    self.status = invalid ? .invalid : .unavailable
                } else {
                    self.status = .idle
                }
            }
            self?.request = nil
            self?.scheduleIfNeeded()
        }
    }

    func dismiss(skip: Bool) {
        guard let notice else { return }
        if skip { defaults.set(notice.build, forKey: Key.skipped) }
        else { defaults.removeObject(forKey: Key.skipped) }
        self.notice = nil
        status = skip ? .skipped : .later
    }
}

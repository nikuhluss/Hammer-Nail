//
//  JobCompletionBannerQueue.swift
//  Hammer + Nail
//
//  Queues non-blocking job-complete celebrations so play is never interrupted
//  by a modal alert — and so completions that happen while another screen is
//  open still show when the player returns.
//

import Foundation

struct JobCompletionBannerItem: Equatable {
    let jobName: String
    let blurb: String
    let builderBucksEarned: Int
    let completedJobCount: Int

    var title: String {
        if jobName.hasPrefix("Work Order") || blurb.contains("Repeatable contractor") {
            return completedJobCount > 1 ? "Work Orders Complete!" : "Work Order Complete!"
        }
        return completedJobCount > 1 ? "Jobs Complete!" : "Job Complete!"
    }

    var body: String {
        if completedJobCount == 1 {
            return "\(jobName)\n\(blurb)\n+\(builderBucksEarned) Builder Bucks"
        }
        let noun = jobName.hasPrefix("Work Order") ? "work orders" : "jobs"
        return "Finished \(completedJobCount) \(noun) ending with \(jobName).\n+\(builderBucksEarned) Builder Bucks"
    }

    static func from(jobs: [JobDefinition], bucks: Int) -> JobCompletionBannerItem? {
        guard let last = jobs.last else { return nil }
        return JobCompletionBannerItem(
            jobName: jobs.count == 1 ? last.name : jobs.map(\.name).joined(separator: ", "),
            blurb: last.blurb,
            builderBucksEarned: bucks,
            completedJobCount: jobs.count
        )
    }
}

final class JobCompletionBannerQueue {
    private(set) var pending: [JobCompletionBannerItem] = []
    private(set) var isShowing = false

    var hasPending: Bool { !pending.isEmpty }

    func enqueue(_ item: JobCompletionBannerItem) {
        pending.append(item)
    }

    func enqueue(jobs: [JobDefinition], bucks: Int) {
        guard let item = JobCompletionBannerItem.from(jobs: jobs, bucks: bucks) else { return }
        enqueue(item)
    }

    /// Puts back a banner that was covered before the player could read it.
    func requeueFirst(_ item: JobCompletionBannerItem) {
        pending.insert(item, at: 0)
    }

    /// Returns the next item to show, or nil if busy / empty.
    func dequeueIfIdle() -> JobCompletionBannerItem? {
        guard !isShowing, !pending.isEmpty else { return nil }
        isShowing = true
        return pending.removeFirst()
    }

    /// Call when the on-screen banner finishes animating out.
    func markDisplayFinished() {
        isShowing = false
    }

    func clear() {
        pending.removeAll()
        isShowing = false
    }
}

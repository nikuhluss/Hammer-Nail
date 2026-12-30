//
//  HelperWorkshopNodesTests.swift
//  Hammer + NailTests
//

import SceneKit
import Testing
@testable import HammerAndNail

@MainActor
struct HelperWorkshopNodesTests {

    private func figures(in scene: SCNScene) -> [SCNNode] {
        scene.rootNode.childNode(withName: HelperWorkshopNodes.rootName, recursively: false)?.childNodes ?? []
    }

    private var fullCrew: [String: Int] {
        Dictionary(uniqueKeysWithValues: GameCatalog.helpers.map { ($0.id, 50) })
    }

    @Test func secondFigureAppearsAtFirstMilestone() {
        #expect(HelperWorkshopNodes.visibleFigureCount(owned: 0) == 0)
        #expect(HelperWorkshopNodes.visibleFigureCount(owned: 1) == 1)
        #expect(HelperWorkshopNodes.visibleFigureCount(owned: 9) == 1)
        #expect(HelperWorkshopNodes.visibleFigureCount(owned: 10) == 2)
        #expect(HelperWorkshopNodes.visibleFigureCount(owned: 500) == 2)
    }

    @Test func repeatedSyncKeepsExistingFigures() throws {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: ["apprentice": 1])
        let original = try #require(figures(in: scene).first)

        HelperWorkshopNodes.sync(in: scene, helperCounts: ["apprentice": 2])
        #expect(figures(in: scene).count == 1)
        #expect(figures(in: scene).first === original)

        HelperWorkshopNodes.sync(in: scene, helperCounts: ["apprentice": 10, "crane": 1])
        #expect(figures(in: scene).count == 3)
        #expect(figures(in: scene).contains { $0 === original })
    }

    @Test func dismissedCrewLeavesTheScene() {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: fullCrew)
        #expect(figures(in: scene).count == GameCatalog.helpers.count * 2)
        HelperWorkshopNodes.sync(in: scene, helperCounts: [:])
        #expect(figures(in: scene).isEmpty)
    }

    @Test func fullCrewStaysClearOfTheNailAndOutOfTapHitTests() {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: fullCrew)
        for figure in figures(in: scene) {
            figure.enumerateHierarchy { node, _ in
                #expect(node.categoryBitMask == HelperWorkshopNodes.categoryBitMask)
                guard node.geometry != nil else { return }
                let (low, high) = node.boundingBox
                let corners = [low.x, high.x].flatMap { x in
                    [low.y, high.y].flatMap { y in
                        [low.z, high.z].map { z in
                            node.convertPosition(SCNVector3(x, y, z), to: scene.rootNode).x
                        }
                    }
                }
                let isLeft = corners.allSatisfy { $0 < -0.35 }
                let isRight = corners.allSatisfy { $0 > 0.35 }
                #expect(isLeft || isRight, "\(figure.name ?? "") covers the nail")
            }
        }
    }

    // MARK: - Tasks

    @Test func everyoneStartsOnADifferentTask() {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: fullCrew)
        let tasks = figures(in: scene).compactMap(WorkerTask.current)
        #expect(tasks.count == HelperWorkshopNodes.people.count * 2)
        #expect(Set(tasks).count == tasks.count)
    }

    @Test func nextTaskIsNewAndFreeWhenItCanBe() {
        var random = SystemRandomNumberGenerator()
        for current in WorkerTask.allCases {
            let free: Set<WorkerTask> = [current == .coffee ? .sawing : .coffee]
            let busy = Set(WorkerTask.allCases).subtracting(free).subtracting([current])
            for _ in 0..<20 {
                #expect(free.contains(WorkerTask.next(after: current, busy: busy, using: &random)))
                #expect(WorkerTask.next(after: current, busy: Set(WorkerTask.allCases), using: &random) != current)
            }
        }
    }

    @Test func theShiftMovesOneWorkerAtATimeAndKeepsEveryoneBusy() {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: fullCrew)
        let workers = figures(in: scene).filter { WorkerTask.current(of: $0) != nil }
        var shift = WorkerShift()
        var changes = 0
        let start = Date(timeIntervalSinceReferenceDate: 0)
        for step in 0..<2_400 { // Ten minutes of idle ticks.
            let before = workers.map(WorkerTask.current)
            shift.tick(in: scene, now: start.addingTimeInterval(Double(step) * 0.25))
            let after = workers.map(WorkerTask.current)
            let changed = zip(before, after).filter { $0 != $1 }.count
            #expect(changed <= 1)
            #expect(Set(after).count == workers.count)
            changes += changed
        }
        // Six workers, about every seven seconds each.
        #expect((350...700).contains(changes))
    }

    @Test func swappingTasksLeavesOneToolAndStaysClearOfTheNail() throws {
        let scene = SCNScene()
        HelperWorkshopNodes.sync(in: scene, helperCounts: ["apprentice": 10])
        for worker in figures(in: scene) {
            let isLeft = worker.position.x < 0
            for task in WorkerTask.allCases {
                task.start(on: worker, facing: isLeft ? -1 : 1, animated: false)
                #expect(WorkerTask.current(of: worker) == task)
                #expect(worker.childNodes.filter { $0.name?.hasPrefix(WorkerTask.nodeName) == true }.count == 1)
                worker.enumerateHierarchy { node, _ in
                    #expect(node.categoryBitMask == HelperWorkshopNodes.categoryBitMask)
                    guard node.geometry != nil else { return }
                    let x = node.convertPosition(SCNVector3Zero, to: scene.rootNode).x
                    #expect(isLeft ? x < -0.5 : x > 0.5, "\(task) reaches the nail")
                }
            }
        }
    }

    @Test func theJobGoesUpPieceByPiece() throws {
        #expect(JobsiteProject.visiblePieces(progress: 0) == 0)
        #expect(JobsiteProject.visiblePieces(progress: 1) == JobsiteProject.pieceCount)
        let scene = SCNScene()
        for progress in [0.5, 0.99, 0.0] {
            JobsiteProject.sync(in: scene, progress: progress)
            let root = try #require(scene.rootNode.childNode(withName: JobsiteProject.rootName, recursively: false))
            #expect(root.childNodes.count == JobsiteProject.pieceCount)
            #expect(root.childNodes.filter { !$0.isHidden }.count == JobsiteProject.visiblePieces(progress: progress))
        }
    }

    @Test func mixedBatchIsNotAnnouncedAsWorkOrders() {
        let finalJob = GameCatalog.jobs[GameCatalog.jobs.count - 1]
        let mixed = JobCompletionBannerItem.from(jobs: [finalJob, GameCatalog.workOrder(number: 1)], bucks: 1)
        #expect(mixed?.title == "Jobs Complete!")

        let orders = JobCompletionBannerItem.from(
            jobs: [GameCatalog.workOrder(number: 1), GameCatalog.workOrder(number: 2)], bucks: 1
        )
        #expect(orders?.title == "Work Orders Complete!")
        #expect(JobCompletionBannerItem.from(jobs: [GameCatalog.workOrder(number: 1)], bucks: 1)?.title == "Work Order Complete!")
    }
}

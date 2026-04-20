import Foundation
import CoreData
import SwiftUI
import Combine

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var upcomingClasses: [ScheduleItem] = []
    @Published private(set) var openTasks: [TaskItem] = []

    func refresh(using context: NSManagedObjectContext) {
        let scheduleRequest = ScheduleItem.fetchRequest()
        scheduleRequest.sortDescriptors = [NSSortDescriptor(keyPath: \ScheduleItem.start, ascending: true)]
        scheduleRequest.predicate = NSPredicate(format: "start >= %@", Date() as NSDate)
        scheduleRequest.fetchLimit = 3
        if let list = try? context.fetch(scheduleRequest) {
            upcomingClasses = list
        } else {
            upcomingClasses = []
        }

        let taskRequest = TaskItem.fetchRequest()
        taskRequest.sortDescriptors = [NSSortDescriptor(keyPath: \TaskItem.dueDate, ascending: true)]
        taskRequest.predicate = NSPredicate(format: "isCompleted == NO")
        taskRequest.fetchLimit = 5
        if let list = try? context.fetch(taskRequest) {
            openTasks = list
        } else {
            openTasks = []
        }
    }
}

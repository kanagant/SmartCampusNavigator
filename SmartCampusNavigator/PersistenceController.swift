import Foundation
import CoreData

final class PersistenceController {
    static let shared = PersistenceController()
    let container: NSPersistentContainer
    private init() {
        container = NSPersistentContainer(name: "SmartCampusNavigator")
        container.loadPersistentStores { _, error in
            if let error = error {
                print("Core Data load error: \(error.localizedDescription)")
            }
        }
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.automaticallyMergesChangesFromParent = true
    }
}

@objc(ScheduleItem)
public class ScheduleItem: NSManagedObject {}

extension ScheduleItem {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<ScheduleItem> { NSFetchRequest<ScheduleItem>(entityName: "ScheduleItem") }
    @NSManaged public var id: UUID?
    @NSManaged public var title: String?
    @NSManaged public var start: Date?
    @NSManaged public var end: Date?
    @NSManaged public var location: String?
}

@objc(TaskItem)
public class TaskItem: NSManagedObject {}

extension TaskItem {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<TaskItem> { NSFetchRequest<TaskItem>(entityName: "TaskItem") }
    @NSManaged public var id: UUID?
    @NSManaged public var title: String?
    @NSManaged public var dueDate: Date?
    @NSManaged public var isCompleted: Bool
    @NSManaged public var notes: String?
}

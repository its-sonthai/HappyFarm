import HappyFarmCore
import HappyFarmPersistence
import SwiftUI

@main
struct HappyFarmApp: App {
    @State private var store: GameStore

    init() {
        do {
            let catalog = try GameCatalog.loadBundled()
            let repository: FarmRepository
            if let swiftDataRepo = try? SwiftDataFarmRepository(inMemory: false) {
                repository = swiftDataRepo
            } else {
                repository = InMemoryFarmRepository()
            }
            _store = State(initialValue: GameStore(catalog: catalog, repository: repository))
        } catch {
            fatalError("Failed to initialize HappyFarm GameCatalog: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootContainerView(store: store)
        }
    }
}

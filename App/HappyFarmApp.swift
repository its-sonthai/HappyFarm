import HappyFarmCore
import HappyFarmPersistence
import SwiftUI

@main
struct HappyFarmApp: App {
    @State private var store: GameStore

    init() {
        do {
            let catalog = try GameCatalog.loadBundled()
            let repository = InMemoryFarmRepository()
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

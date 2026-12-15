import Foundation

public enum GameError: Error, Equatable, Sendable {
    case invalidQuantity
    case itemNotFound(String)
    case cropNotFound(String)
    case animalNotFound(String)
    case buildingNotFound(String)
    case recipeNotFound(String)
    case zoneNotFound(String)
    case decorationNotFound(String)
    case entityNotFound(UUID)

    case itemLocked(requiredLevel: Int)
    case insufficientCoins(required: Int, available: Int)
    case insufficientGems(required: Int, available: Int)
    case insufficientItems(itemId: String, required: Int, available: Int)
    case itemNotSellable(String)
    case storageFull(bucket: StorageBucket, needed: Int, available: Int)
    case maxUpgradeReached

    case invalidPlotState
    case noAvailablePlotsToPlace
    case tileOutOfBounds(GridCoord)
    case tileLocked(GridCoord)
    case tileOccupied(GridCoord)

    case penFull(capacity: Int)
    case animalNotHungry
    case animalNotReady
    case queueFull(maxSlots: Int)
    case outputTrayFull(maxTray: Int)
    case nothingToCollect
    case nothingToSpeedUp
    case zoneAlreadyUnlocked(String)
    case alreadyBuilt(String)

    case questNotCompleted
    case alreadyClaimed
    case orderOnCooldown
    case alreadyPurchased(String)
    case duplicateTransaction(String)
    case dailyAdLimitReached(maxPerDay: Int)
    case unsupportedAction
    case catalogLoadFailed(String)
    case catalogValidationFailed(String)

    public func message(for language: AppLanguage) -> String {
        switch self {
        case .invalidQuantity:
            return language == .vi ? "Số lượng không hợp lệ." : "Invalid quantity."
        case .itemLocked(let level):
            return language == .vi ? "Cần đạt Cấp \(level) để mở khóa." : "Requires Level \(level) to unlock."
        case .insufficientCoins(let req, _):
            return language == .vi ? "Không đủ Xu (cần \(req))." : "Not enough Coins (need \(req))."
        case .insufficientGems(let req, _):
            return language == .vi ? "Không đủ Kim Cương (cần \(req))." : "Not enough Gems (need \(req))."
        case .insufficientItems(_, let req, _):
            return language == .vi ? "Không đủ nguyên liệu (cần \(req))." : "Not enough ingredients (need \(req))."
        case .storageFull(let bucket, _, _):
            let name = bucket == .silo ? "Silo" : "Barn"
            return language == .vi ? "Kho \(name) đã đầy! Hãy bán bớt hoặc nâng cấp kho." : "\(name) storage is full! Sell items or upgrade storage."
        case .invalidPlotState:
            return language == .vi ? "Ô đất chưa sẵn sàng cho thao tác này." : "Plot is not in a valid state for this action."
        case .penFull(let cap):
            return language == .vi ? "Chuồng đã đầy (\(cap) con). Hãy nâng cấp chuồng." : "Pen is full (\(cap) animals). Upgrade the pen first."
        case .queueFull:
            return language == .vi ? "Hàng đợi sản xuất đã đầy." : "Production queue is full."
        case .tileOccupied:
            return language == .vi ? "Vị trí này đã có công trình khác." : "This space is already occupied."
        case .tileLocked:
            return language == .vi ? "Khu đất này chưa được mở khóa." : "This land area is still locked."
        case .alreadyBuilt:
            return language == .vi ? "Công trình này đã được xây dựng rồi." : "This building has already been built."
        case .animalNotHungry:
            return language == .vi ? "Vật nuôi đã no và đang sản xuất." : "Animals are already fed."
        case .animalNotReady:
            return language == .vi ? "Sản phẩm chưa sẵn sàng thu hoạch." : "Animal product is not ready yet."
        case .outputTrayFull:
            return language == .vi ? "Khay thành phẩm đã đầy, hãy thu hoạch trước!" : "Output tray is full. Collect items first!"
        case .maxUpgradeReached:
            return language == .vi ? "Đã đạt cấp nâng cấp tối đa!" : "Maximum upgrade level reached!"
        case .zoneAlreadyUnlocked:
            return language == .vi ? "Khu đất này đã được mở khóa." : "This land zone is already unlocked."
        case .questNotCompleted:
            return language == .vi ? "Nhiệm vụ chưa hoàn thành." : "Quest is not completed yet."
        case .alreadyClaimed:
            return language == .vi ? "Bạn đã nhận phần thưởng này rồi." : "This reward has already been claimed."
        case .orderOnCooldown:
            return language == .vi ? "Đơn hàng mới đang được chuẩn bị." : "A new order is on its way."
        case .alreadyPurchased:
            return language == .vi ? "Bạn đã sở hữu gói vật phẩm này rồi." : "You already own this pack."
        case .duplicateTransaction:
            return language == .vi ? "Giao dịch này đã được cộng thưởng trước đó." : "This purchase has already been applied."
        case .dailyAdLimitReached(let maxPerDay):
            return language == .vi
                ? "Bạn đã nhận đủ \(maxPerDay)/\(maxPerDay) lượt quà hỗ trợ hôm nay."
                : "You've claimed all \(maxPerDay)/\(maxPerDay) daily bonus gifts today."
        default:
            return language == .vi ? "Không thể thực hiện thao tác lúc này." : "Action could not be completed."
        }
    }
}

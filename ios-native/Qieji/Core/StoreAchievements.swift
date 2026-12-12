import Foundation

/// 成就（2.2 改版第 7 項）：存檔成功、打開讀完之後對一次。
/// 數行數要走過每一張紙的每一行（千行的紙也是），放在背景數，主執行緒只拿結果記下來、跳提示，打字和捲動不會頓
extension Store {
    private static let achievementQueue = DispatchQueue(label: "org.domyweb.qieji.achievements", qos: .utility)

    func checkAchievements() {
        guard loaded, !frozen else { return }
        let snapshot = book
        let target = achievements
        let epoch = target.epoch
        Store.achievementQueue.async {
            let earned = QiejiAchievements.earned(snapshot)
            DispatchQueue.main.async {
                // 算的途中清除了所有資料：這份是清之前的，不准拿來解鎖
                guard target.epoch == epoch else { return }
                target.sync(earned: earned)
            }
        }
    }
}

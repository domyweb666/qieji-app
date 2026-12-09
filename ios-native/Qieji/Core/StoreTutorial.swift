import Foundation

extension Store {
    /// 設定「手勢」頁的「再拿一張「從這裡開始」」（2.2 第 6 項）：七行教學紙放進目錄第一個空位（沒有空位就排最後），
    /// 不換紙、提示條說放好了。這張有記號、不算沒動過的教學紙：開著 iCloud 照樣同步
    func giveTutorial() {
        let now = Clock.now()
        let note = Tutorial.again(now: now)
        edit { book in
            book.notes.append(note)
            Seats.seatFirstHole(&book, noteID: note.id, now: now)
        }
        toast = Toast(text: Words.tutorialBack)
    }
}

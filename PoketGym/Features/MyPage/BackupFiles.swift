import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The backup as a file to share or save to Files: "PokétGym 백업 2026-10-23.json". The data is
/// gathered only when the share sheet asks for it, not every time Settings redraws.
struct BackupFile: Transferable {
    let store: WorkoutStore

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let backup = await file.store.makeBackup()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("PokétGym 백업 \(day(backup.createdAt)).json")
            try backup.encoded().write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }

    static func day(_ date: Date) -> String { date.formatted(.iso8601.year().month().day()) }
}

/// Every set as a CSV file for a spreadsheet, built when shared.
struct SetsCSVFile: Transferable {
    let store: WorkoutStore

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let csv = await file.store.setsCSV()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("PokétGym 운동 기록 \(BackupFile.day(.now)).csv")
            // A byte-order mark so Excel opens the Korean names correctly.
            try Data(("\u{FEFF}" + csv).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

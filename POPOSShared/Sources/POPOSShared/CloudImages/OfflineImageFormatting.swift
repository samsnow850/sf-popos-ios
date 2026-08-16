//
//  OfflineImageFormatting.swift
//  POPOSShared
//
//  Shared number and date formatting for the offline photos UI, so the download screen,
//  the storage summary, and VoiceOver labels all describe sizes the same way.
//

import Foundation

public enum OfflineImageFormatting {
    /// Human-readable byte size, e.g. "165 MB". Uses the file-size convention the rest of
    /// iOS uses so the number matches Settings › General › iPhone Storage.
    public static func byteSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.isAdaptive = true
        // Without this, zero renders as "Zero KB", which reads oddly next to a progress count.
        formatter.allowsNonnumericFormatting = false
        return formatter.string(fromByteCount: max(0, bytes))
    }

    /// Medium date, no time, e.g. "Jul 26, 2026".
    public static func updatedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    /// Whole-percent string for progress labels and VoiceOver values.
    public static func percent(_ fraction: Double) -> String {
        let clamped = min(1.0, max(0.0, fraction))
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: clamped)) ?? "\(Int(clamped * 100))%"
    }
}

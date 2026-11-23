# HiTech Sovereign Intelligence — iOS WidgetKit & Share Extension Setup

This document specifies the exact native Swift configuration and implementation files for iOS 17+ WidgetKit and Share Extension integration with HiTech.

## Overview

The HiTech Flutter application synchronizes executive status and deep links through `SmartWidgetService` using standard keys mirrored to iOS App Groups:
- **App Group Identifier**: `group.com.hitech.executive`
- **Deep Link Schema**: `hitech://` (`hitech://quick_ask`, `hitech://voice`, `hitech://chat`, `hitech://briefing`, `hitech://vault`)

---

## 1. App Groups Entitlement

In Xcode:
1. Select the `Runner` target &rarr; **Signing & Capabilities** &rarr; **+ Capability** &rarr; **App Groups**.
2. Add `group.com.hitech.executive`.
3. Create a new Widget Extension target: `HiTechWidgets`.
4. Add the same App Group (`group.com.hitech.executive`) to `HiTechWidgets`.
5. Create a new Share Extension target: `HiTechShare`.
6. Add the same App Group (`group.com.hitech.executive`) to `HiTechShare`.

---

## 2. Widget Extension Implementation (`HiTechWidgetBundle.swift`)

Create the following file in your Xcode `HiTechWidgets` target:

```swift
import WidgetKit
import SwiftUI

@main
struct HiTechWidgetBundle: WidgetBundle {
    var body: some Widget {
        HiTechExecutiveStatusWidget()
        HiTechQuickActionWidget()
    }
}

// MARK: - Timeline Provider
struct HiTechStatusProvider: TimelineProvider {
    let suiteName = "group.com.hitech.executive"
    
    func placeholder(in context: Context) -> HiTechEntry {
        HiTechEntry(
            date: Date(),
            topTask: "Review Q3 Strategic Liquidity Memo",
            headline: "HiTech Sovereign Intelligence Active",
            isVaultLocked: true,
            activeSessions: 3
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HiTechEntry) -> Void) {
        completion(fetchCurrentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HiTechEntry>) -> Void) {
        let entry = fetchCurrentEntry()
        // Refresh every 15 minutes
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 15, to: Date())!
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
    
    private func fetchCurrentEntry() -> HiTechEntry {
        let defaults = UserDefaults(suiteName: suiteName)
        let topTask = defaults?.string(forKey: "widget_top_task") ?? "Review Q3 Strategic Liquidity Memo"
        let headline = defaults?.string(forKey: "widget_headline") ?? "HiTech Sovereign Intelligence Active"
        let isVaultLocked = defaults?.bool(forKey: "widget_vault_locked") ?? true
        let activeSessions = defaults?.integer(forKey: "widget_active_sessions") ?? 0
        
        return HiTechEntry(
            date: Date(),
            topTask: topTask,
            headline: headline,
            isVaultLocked: isVaultLocked,
            activeSessions: activeSessions
        )
    }
}

struct HiTechEntry: TimelineEntry {
    let date: Date
    let topTask: String
    let headline: String
    let isVaultLocked: Bool
    let activeSessions: Int
}

// MARK: - Executive Status Widget (Medium)
struct HiTechExecutiveStatusWidget: Widget {
    let kind: String = "HiTechExecutiveStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HiTechStatusProvider()) { entry in
            HiTechStatusWidgetView(entry: entry)
                .containerBackground(Color(red: 0.05, green: 0.05, blue: 0.05), for: .widget)
        }
        .configurationDisplayName("HiTech Executive Pulse")
        .description("Glanceable top priority, market headline, and vault status.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct HiTechStatusWidgetView: View {
    let entry: HiTechEntry
    let goldColor = Color(red: 0.85, green: 0.70, blue: 0.40)
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("HITECH")
                    .font(.system(size: 11, weight: .bold, design: .serif))
                    .foregroundColor(goldColor)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: entry.isVaultLocked ? "lock.fill" : "lock.open.fill")
                        .font(.system(size: 10))
                        .foregroundColor(entry.isVaultLocked ? .gray : goldColor)
                    Text(entry.isVaultLocked ? "Vault Locked" : "Vault Open")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                }
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text("TOP STRATEGIC FOCUS")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.gray)
                Text(entry.topTask)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            
            Divider().background(Color.white.opacity(0.1))
            
            HStack {
                Link(destination: URL(string: "hitech://quick_ask")!) {
                    Label("Quick Ask", systemImage: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(goldColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(goldColor.opacity(0.15))
                        .cornerRadius(6)
                }
                
                Link(destination: URL(string: "hitech://voice")!) {
                    Label("Voice", systemImage: "waveform")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(6)
                }
                
                Spacer()
            }
        }
        .padding(12)
    }
}

// MARK: - Quick Action Widget (Small)
struct HiTechQuickActionWidget: Widget {
    let kind: String = "HiTechQuickActionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HiTechStatusProvider()) { entry in
            VStack(spacing: 12) {
                Text("HITECH")
                    .font(.system(size: 10, weight: .bold, design: .serif))
                    .foregroundColor(Color(red: 0.85, green: 0.70, blue: 0.40))
                
                Link(destination: URL(string: "hitech://quick_ask")!) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24))
                        .foregroundColor(Color(red: 0.85, green: 0.70, blue: 0.40))
                        .frame(width: 48, height: 48)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Circle())
                }
                
                Text("Tap to Consult")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.gray)
            }
            .containerBackground(Color(red: 0.05, green: 0.05, blue: 0.05), for: .widget)
        }
        .configurationDisplayName("Quick Consult")
        .description("One-tap executive consultation.")
        .supportedFamilies([.systemSmall])
    }
}
```

---

## 3. iOS Share Extension (`ShareViewController.swift`)

Create the following file in your Xcode `HiTechShare` target:

```swift
import UIKit
import Social
import UniformTypeIdentifiers

class ShareViewController: UIViewController {
    let suiteName = "group.com.hitech.executive"

    override func viewDidLoad() {
        super.viewDidLoad()
        extractSharedContent()
    }

    private func extractSharedContent() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
            return
        }

        for item in items {
            guard let attachments = item.attachments else { continue }
            for provider in attachments {
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { [weak self] (data, error) in
                        if let text = data as? String {
                            self?.saveAndLaunch(sharedText: text)
                        }
                    }
                    return
                }
            }
        }
        
        self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }

    private func saveAndLaunch(sharedText: String) {
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.set(sharedText, forKey: "pending_share_text")
        defaults?.set(Date().timeIntervalSince1970, forKey: "pending_share_timestamp")
        defaults?.synchronize()

        // Launch main app via custom URL scheme
        if let url = URL(string: "hitech://capture") {
            var responder: UIResponder? = self
            while responder != nil {
                if let application = responder as? UIApplication {
                    application.open(url, options: [:], completionHandler: nil)
                    break
                }
                responder = responder?.next
            }
        }

        self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
}
```

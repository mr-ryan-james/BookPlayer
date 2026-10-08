//
//  AppIconView.swift
//  BookPlayer
//
//  Created by Gianni Carlo on 27/7/25.
//  Copyright © 2025 BookPlayer LLC. All rights reserved.
//

import BookPlayerKit
import SwiftUI
import WidgetKit

struct AppIconView: View {
  @AppStorage(Constants.UserDefaults.appIcon, store: UserDefaults(suiteName: Constants.ApplicationGroupIdentifier))
  var appIcon: String = "Default"

  let icon: Icon

  @Environment(\.loadingState) private var loadingState
  @EnvironmentObject var theme: ThemeViewModel

  var body: some View {
    Button {
      Task {
        do {
          try await updateAppIcon(icon)
        } catch {
          self.loadingState.error = error
        }
      }
    } label: {
      HStack(spacing: Spacing.S) {
        Image(uiImage: UIImage(named: icon.imageName)!)
          .resizable()
          .frame(width: 57, height: 57)
          .mask {
            RoundedRectangle(cornerRadius: 8)
          }
          .padding(.vertical, Spacing.S3)

        VStack(alignment: .leading) {
          Text(icon.title)
            .bpFont(.title)
            .foregroundStyle(theme.primaryColor)
          Text(icon.author)
            .bpFont(.caption)
            .foregroundStyle(theme.secondaryColor)
        }

        Spacer()

        if appIcon == icon.title {
          Image(systemName: "checkmark")
            .foregroundColor(theme.linkColor)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  func updateAppIcon(_ icon: Icon) async throws {
    guard UIApplication.shared.supportsAlternateIcons else {
      throw "icon_error_description".localized
    }

    let iconName = icon.id == "Default" ? nil : icon.id
    try await UIApplication.shared.setAlternateIconName(iconName)
    appIcon = icon.title
    WidgetCenter.shared.reloadAllTimelines()
  }
}

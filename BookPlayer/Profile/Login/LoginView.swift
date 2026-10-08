//
//  LoginView.swift
//  BookPlayer
//
//  Created by Gianni Carlo on 1/8/25.
//  Copyright © 2025 BookPlayer LLC. All rights reserved.
//

import AuthenticationServices
import BookPlayerKit
import SwiftUI

struct LoginView: View {
  @State private var loadingState = LoadingOverlayState()
  @State private var showPasskeyRegistration = false

  @EnvironmentObject private var theme: ThemeViewModel
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    ZStack(alignment: .bottom) {
      Form {
        LoginDisclaimerSectionView()
      }
      .applyListStyle(with: theme, background: theme.systemGroupedBackgroundColor)
      .safeAreaInset(edge: .bottom) {
        Color.clear
          .frame(height: 88)
      }

      VStack(spacing: Spacing.S) {
        AppleSignInLink { _ in
          dismiss()
        }

        // Continue with Passkey - goes to registration/sign-in screen
        ContinueWithPasskeyButton {
          showPasskeyRegistration = true
        }
        .padding(.bottom, Spacing.S)
      }
    }
    .environment(\.loadingState, loadingState)
    .listSectionSpacing(Spacing.S2)
    .navigationTitle("account_title")
    .navigationBarTitleDisplayMode(.inline)
    .errorAlert(error: $loadingState.error)
    .loadingOverlay(loadingState.show)
    .sheet(isPresented: $showPasskeyRegistration) {
      PasskeyRegistrationView { _ in
        showPasskeyRegistration = false
        dismiss()
      }
    }
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark")
            .foregroundStyle(theme.linkColor)
        }
      }
    }
  }

}

#Preview {
  NavigationStack {
    LoginView()
  }
  .environmentObject(ThemeViewModel())
}

//
//  AccountServiceTests.swift
//  BookPlayerTests
//
//  Created by gianni.carlo on 23/4/22.
//  Copyright © 2022 BookPlayer LLC. All rights reserved.
//

import Foundation

@testable import BookPlayer
@testable import BookPlayerKit
import Combine
import XCTest

class AccountServiceTests: XCTestCase {
  var sut: AccountService!
  var mockKeychain: KeychainServiceProtocol!

  override func setUp() {
    DataTestUtils.clearFolderContents(url: DataManager.getProcessedFolderURL())
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    self.mockKeychain = KeychainServiceMock()
    self.sut = AccountService()
    self.sut.setup(
      dataManager: dataManager,
      client: NetworkClientMock(mockedResponse: Empty()),
      keychain: self.mockKeychain
    )
    self.sut.dataManager.saveContext()
  }

  func testUpdateAccount() {
    self.sut.updateAccount(
      id: "1",
      email: "test@email.com",
      donationMade: true,
      hasSubscription: true
    )

    let storedAccount = sut.getAccount()
    XCTAssert(storedAccount?.id == "1")
    XCTAssert(storedAccount?.email == "test@email.com")
    XCTAssert(storedAccount?.donationMade == true)
    XCTAssert(storedAccount?.hasSubscription == true)
  }

  func testGetId() {
    self.sut.updateAccount(id: "2")
    XCTAssert(self.sut.getAccountId() == "2")
  }

  func testLogout() throws {
    self.sut.updateAccount(
      id: "1",
      email: "test@email.com",
      donationMade: true,
      hasSubscription: true
    )

    try self.sut.logout()

    XCTAssert(try mockKeychain.get(.token) == nil)
    let account = self.sut.getAccount()
    XCTAssert(account?.donationMade == true)
    XCTAssert(account?.hasSubscription == false)
    XCTAssert(account?.id.isEmpty == true)
    XCTAssert(account?.email.isEmpty == true)
  }

  func testDeleteAccoount() async throws {
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let mockResponse = DeleteResponse(message: "success")
    let keychainMock = KeychainServiceMock()

    self.sut = AccountService()
    self.sut.setup(
      dataManager: dataManager,
      client: NetworkClientMock(mockedResponse: mockResponse),
      keychain: keychainMock
    )

    XCTAssert(self.sut.hasAccount() == true)
    let result = try await self.sut.deleteAccount()
    XCTAssert(result == "success")
    XCTAssert(self.sut.hasAccount() == true)
    XCTAssert(self.sut.getAccount()?.hasSubscription == false)
    XCTAssert(try keychainMock.get(.token) == nil)
  }

  func testSubscriptionAttemptIsRejectedBeforeContactingTheStore() async {
    let option = PricingModel(id: "unavailable-test-product", title: "Test", price: 0)
    do {
      _ = try await sut.subscribe(option: option)
      XCTFail("The personal fork must reject purchase attempts")
    } catch AccountError.testFlightPurchasesDisabled {
      // The guard rejects the request before product lookup or purchase.
    } catch {
      XCTFail("Unexpected error: \(error)")
    }
    XCTAssertFalse(sut.getAccount()?.hasSubscription ?? true)
  }

  func testRestoreAttemptIsRejectedBeforeContactingTheStore() async {
    do {
      _ = try await sut.restorePurchases()
      XCTFail("The personal fork must reject purchase restoration")
    } catch AccountError.testFlightPurchasesDisabled {
      // Restoration is disabled along with the removed billing UI.
    } catch {
      XCTFail("Unexpected error: \(error)")
    }
  }
}

//
//  ImportOperationTests.swift
//  BookPlayerTests
//
//  Created by Gianni Carlo on 9/13/18.
//  Copyright © 2018 BookPlayer LLC. All rights reserved.
//

@testable import BookPlayer
@testable import BookPlayerKit
import XCTest

// MARK: - processFiles()

class ImportOperationTests: XCTestCase {
  private var externalFolder: URL!

  override func setUp() {
    super.setUp()
    // Put setup code here. This method is called before the invocation of each test method in the class.
    let documentsFolder = DataManager.getDocumentsFolderURL()
    DataTestUtils.clearFolderContents(url: documentsFolder)
    let sharedFolder = DataManager.getSharedFilesFolderURL()
    DataTestUtils.clearFolderContents(url: sharedFolder)
    externalFolder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try! FileManager.default.createDirectory(at: externalFolder, withIntermediateDirectories: true)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: externalFolder)
    super.tearDown()
  }

  func testProcessOneFile() {
    let filename = "file.txt"
    let bookContents = "bookcontents".data(using: .utf8)!
    let documentsFolder = DataManager.getDocumentsFolderURL()

    // Add test file to Documents folder
    let fileUrl = DataTestUtils.generateTestFile(name: filename, contents: bookContents, destinationFolder: documentsFolder)

    let promise = XCTestExpectation(description: "Process file")
    let promiseFile = expectation(forNotification: .processingFile, object: nil)
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let audioMetadataService = AudioMetadataService()
    let libraryService = LibraryService()
    libraryService.setup(dataManager: dataManager, audioMetadataService: audioMetadataService)
    let operation = ImportOperation(files: [fileUrl],
                                    libraryService: libraryService)

    operation.completionBlock = {
      // Test file should no longer be in the Documents folder,
      // but when testing on simulator, the security scope is resolved
      XCTAssert(!FileManager.default.fileExists(atPath: fileUrl.path))

      XCTAssertNotNil(operation.files.first)
      XCTAssertNotNil(operation.processedFiles.first)

      let processedFile = operation.processedFiles.first!

      // Test file exists in new location
      XCTAssert(FileManager.default.fileExists(atPath: processedFile.path))

      let content = FileManager.default.contents(atPath: processedFile.path)!
      XCTAssert(content == bookContents)

      promise.fulfill()
    }

    operation.start()

    wait(for: [promise, promiseFile], timeout: 15)
  }

  func testProcessFileFromSharedFolder() {
    let filename = "shared_file.txt"
    let bookContents = "sharedbookcontents".data(using: .utf8)!
    let sharedFolder = DataManager.getSharedFilesFolderURL()

    // Add test file to the App Group SharedFiles folder (Share-extension drop location)
    let fileUrl = DataTestUtils.generateTestFile(name: filename, contents: bookContents, destinationFolder: sharedFolder)

    let promise = XCTestExpectation(description: "Process shared file")
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let audioMetadataService = AudioMetadataService()
    let libraryService = LibraryService()
    libraryService.setup(dataManager: dataManager, audioMetadataService: audioMetadataService)
    let operation = ImportOperation(files: [fileUrl], libraryService: libraryService)

    operation.completionBlock = {
      // Source in SharedFiles should be cleaned up after import (isAppManagedSource)
      XCTAssertFalse(FileManager.default.fileExists(atPath: fileUrl.path))

      XCTAssertNotNil(operation.processedFiles.first)
      let processedFile = operation.processedFiles.first!
      XCTAssert(FileManager.default.fileExists(atPath: processedFile.path))
      XCTAssertEqual(FileManager.default.contents(atPath: processedFile.path), bookContents)

      promise.fulfill()
    }

    operation.start()

    wait(for: [promise], timeout: 15)
  }

  func testProcessFileFromInboxFolder() throws {
    let filename = "inbox_file.txt"
    let bookContents = "inboxbookcontents".data(using: .utf8)!
    let inboxFolder = DataManager.getInboxFolderURL()
    try FileManager.default.createDirectory(at: inboxFolder, withIntermediateDirectories: true)

    // Add test file to the Documents/Inbox folder (system inbox for document interactions)
    let fileUrl = DataTestUtils.generateTestFile(name: filename, contents: bookContents, destinationFolder: inboxFolder)

    let promise = XCTestExpectation(description: "Process inbox file")
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let audioMetadataService = AudioMetadataService()
    let libraryService = LibraryService()
    libraryService.setup(dataManager: dataManager, audioMetadataService: audioMetadataService)
    let operation = ImportOperation(files: [fileUrl], libraryService: libraryService)

    operation.completionBlock = {
      // Source in Inbox (a Documents subfolder) should be cleaned up after import
      XCTAssertFalse(FileManager.default.fileExists(atPath: fileUrl.path))

      XCTAssertNotNil(operation.processedFiles.first)
      let processedFile = operation.processedFiles.first!
      XCTAssert(FileManager.default.fileExists(atPath: processedFile.path))
      XCTAssertEqual(FileManager.default.contents(atPath: processedFile.path), bookContents)

      promise.fulfill()
    }

    operation.start()

    wait(for: [promise], timeout: 15)
  }

  func testDeletingExternalSourceAfterImportKeepsPrivateAudioCopy() throws {
    let contents = Data("external audio".utf8)
    let source = externalFolder.appendingPathComponent("external.m4b")
    try contents.write(to: source)
    let operation = ImportOperation(files: [source], libraryService: LibraryServiceProtocolMock())

    run(operation)

    XCTAssertNil(operation.importError)
    XCTAssertTrue(FileManager.default.fileExists(atPath: source.path), "external originals must be preserved")
    let imported = try XCTUnwrap(operation.processedFiles.first)
    XCTAssertEqual(imported, DataManager.getProcessedFolderURL().appendingPathComponent(source.lastPathComponent))
    try FileManager.default.removeItem(at: source)
    XCTAssertEqual(try Data(contentsOf: imported), contents)
  }

  func testSourceDisappearingDuringImportReportsFailureAndImportsRemainingFile() throws {
    let missing = externalFolder.appendingPathComponent("vanishing.m4b")
    let available = externalFolder.appendingPathComponent("available.m4b")
    let contents = Data("available audio".utf8)
    try Data("vanishing audio".utf8).write(to: missing)
    try contents.write(to: available)
    // Delete just as processing starts, after selecting the file but before copying it.
    let observer = NotificationCenter.default.addObserver(forName: .processingFile, object: nil, queue: nil) { notification in
      if notification.userInfo?["filename"] as? String == missing.lastPathComponent {
        try? FileManager.default.removeItem(at: missing)
      }
    }
    defer { NotificationCenter.default.removeObserver(observer) }
    let operation = ImportOperation(files: [missing, available], libraryService: LibraryServiceProtocolMock())

    run(operation)

    XCTAssertEqual(operation.failures.map(\.fileURL), [missing])
    XCTAssertTrue(try XCTUnwrap(operation.importError).localizedDescription.contains(missing.lastPathComponent))
    XCTAssertFalse(try XCTUnwrap(operation.importError).localizedDescription.contains("import_failed_description"))
    XCTAssertEqual(operation.processedFiles.count, 1)
    XCTAssertEqual(try Data(contentsOf: XCTUnwrap(operation.processedFiles.first)), contents)
    XCTAssertFalse(FileManager.default.fileExists(atPath: DataManager.getProcessedFolderURL().appendingPathComponent(missing.lastPathComponent).path))
  }

  func testUnavailableArchiveReportsFailureAndImportsRemainingFile() throws {
    let missing = externalFolder.appendingPathComponent("missing.zip")
    let available = externalFolder.appendingPathComponent("available.m4b")
    let contents = Data("available audio".utf8)
    try contents.write(to: available)
    let operation = ImportOperation(files: [missing, available], libraryService: LibraryServiceProtocolMock())

    run(operation)

    XCTAssertEqual(operation.failures.map(\.fileURL), [missing])
    XCTAssertNotNil(operation.importError)
    XCTAssertEqual(operation.processedFiles.count, 1)
    XCTAssertEqual(try Data(contentsOf: XCTUnwrap(operation.processedFiles.first)), contents)
  }

  func testReimportRestoresMissingLocalAudioAndKeepsBookProgress() throws {
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let book = StubFactory.book(dataManager: dataManager, title: "restore", duration: 120)
    book.currentTime = 42
    let originalRelativePath = book.relativePath
    let localCopy = try XCTUnwrap(book.fileURL)
    try FileManager.default.removeItem(at: localCopy)
    let source = externalFolder.appendingPathComponent(localCopy.lastPathComponent)
    let contents = Data("restored audio".utf8)
    try contents.write(to: source)
    let libraryService = LibraryServiceProtocolMock()
    libraryService.findBooksContainingReturnValue = [book]
    let operation = ImportOperation(files: [source], libraryService: libraryService)

    run(operation)

    XCTAssertNil(operation.importError)
    XCTAssertTrue(operation.processedFiles.isEmpty, "repair must reuse the existing book instead of inserting another")
    XCTAssertEqual(try Data(contentsOf: localCopy), contents)
    XCTAssertEqual(book.relativePath, originalRelativePath)
    XCTAssertEqual(book.currentTime, 42)
    XCTAssertEqual(book.title, "restore")
    XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
  }

  func testFailedReimportKeepsExistingBookAndImportsRemainingFile() throws {
    let dataManager = DataManager(coreDataStack: CoreDataStack(testPath: "/dev/null"))
    let book = StubFactory.book(dataManager: dataManager, title: "restore", duration: 120)
    book.currentTime = 42
    let originalRelativePath = book.relativePath
    let localCopy = try XCTUnwrap(book.fileURL)
    try FileManager.default.removeItem(at: localCopy)
    let missing = externalFolder.appendingPathComponent(localCopy.lastPathComponent)
    let available = externalFolder.appendingPathComponent("available.m4b")
    let contents = Data("available audio".utf8)
    try contents.write(to: available)
    let libraryService = LibraryServiceProtocolMock()
    libraryService.findBooksContainingClosure = { $0 == missing ? [book] : nil }
    let operation = ImportOperation(files: [missing, available], libraryService: libraryService)

    run(operation)

    XCTAssertEqual(operation.failures.map(\.fileURL), [missing])
    XCTAssertNotNil(operation.importError)
    XCTAssertFalse(FileManager.default.fileExists(atPath: localCopy.path))
    XCTAssertEqual(book.relativePath, originalRelativePath)
    XCTAssertEqual(book.currentTime, 42)
    XCTAssertEqual(operation.processedFiles.count, 1)
    XCTAssertEqual(try Data(contentsOf: XCTUnwrap(operation.processedFiles.first)), contents)
  }

  private func run(_ operation: ImportOperation) {
    let finished = expectation(description: "Import finishes")
    operation.completionBlock = { finished.fulfill() }
    operation.start()
    wait(for: [finished], timeout: 15)
    XCTAssertTrue(operation.isFinished)
    XCTAssertFalse(operation.isExecuting)
  }
}

import XCTest
@testable import TuttofareCore
final class QuoteItemsTests:XCTestCase {
 func testProposalRemovesPricesHeadersAndDuplicateRows() {
  let text="""
  Preventivo manutenzione casa
  1. Sostituzione rubinetto cucina 120,00 €
  2) Sostituzione presa elettrica 45,00 €
  • Sistemazione lampadario
  Sistemazione lampadario
  Totale fornitura 165,00 €
  Pagamento riparazione in due rate
  """
  XCTAssertEqual(QuoteItems.suggestions(text),["Sostituzione rubinetto cucina","Sostituzione presa elettrica","Sistemazione lampadario"])
 }
 func testScannedOrUncertainTextIsNotInvented() {XCTAssertEqual(QuoteItems.suggestions("€ 100,00\nMario Rossi\nVia Roma 3"),[])}
}

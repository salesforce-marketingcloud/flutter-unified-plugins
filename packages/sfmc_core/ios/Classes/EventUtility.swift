// Copyright 2026 Salesforce, Inc.
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
//    this list of conditions and the following disclaimer.
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
// 3. Neither the name of Salesforce nor the names of its contributors may be
//    used to endorse or promote products derived from this software without
//    specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
// ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
// LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
// CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
// SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
// INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
// CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
// ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
// POSSIBILITY OF SUCH DAMAGE.

import Foundation
import SFMCSDK

class EventUtility {

    static func eventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let objType = dict["objType"] as? String else { return nil }

        switch objType {
        // iOS SDK uses CustomEvent for both custom and engagement categories
        case "CustomEvent", "EngagementEvent":
            return customEventFromDictionary(dict)
        case "SystemEvent":
            return systemEventFromDictionary(dict)

        case "CartEvent":
            return cartEventFromDictionary(dict)
        case "OrderEvent":
            return orderEventFromDictionary(dict)
        case "CatalogEvent":
            return catalogEventFromDictionary(dict)

        default:
            return nil
        }
    }

    // MARK: - Custom / Category Events

    private static func customEventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let name = dict["name"] as? String else { return nil }
        let attributes = dict["attributes"] as? [String: Any]
        return CustomEvent(name: name, attributes: attributes)
    }

    private static func systemEventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let name = dict["name"] as? String else { return nil }
        let attributes = dict["attributes"] as? [String: Any]
        return SystemEvent(name: name, attributes: attributes)
    }

    // MARK: - Cart Events

    private static func cartEventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let subtype = dict["subtype"] as? String else { return nil }
        guard let items = lineItemsFromArray(dict["lineItems"]), !items.isEmpty else { return nil }

        switch subtype {
        case "add":
            return AddToCartEvent(lineItem: items[0])
        case "remove":
            return RemoveFromCartEvent(lineItem: items[0])
        case "replace":
            return ReplaceCartEvent(lineItems: items)
        default:
            return nil
        }
    }

    // MARK: - Order Events

    private static func orderEventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let subtype = dict["subtype"] as? String else { return nil }
        guard let orderDict = dict["order"] as? [String: Any],
              let order = orderFromDictionary(orderDict) else { return nil }

        switch subtype {
        case "purchase":
            return PurchaseOrderEvent(order: order)
        case "preorder":
            return PreorderEvent(order: order)
        case "cancel":
            return CancelOrderEvent(order: order)
        case "ship":
            return ShipOrderEvent(order: order)
        case "deliver":
            return DeliverOrderEvent(order: order)
        case "return":
            return ReturnOrderEvent(order: order)
        case "exchange":
            return ExchangeOrderEvent(order: order)
        default:
            return nil
        }
    }

    // MARK: - Catalog Events

    private static func catalogEventFromDictionary(_ dict: [String: Any]) -> Any? {
        guard let subtype = dict["subtype"] as? String else { return nil }
        guard let coDict = dict["catalogObject"] as? [String: Any],
              let co = catalogObjectFromDictionary(coDict) else { return nil }

        switch subtype {
        case "comment":
            return CommentCatalogObjectEvent(catalogObject: co)
        case "view":
            return ViewCatalogObjectEvent(catalogObject: co)
        case "quickView":
            return QuickViewCatalogObjectEvent(catalogObject: co)
        case "viewDetail":
            return ViewCatalogObjectDetailEvent(catalogObject: co)
        case "favorite":
            return FavoriteCatalogObjectEvent(catalogObject: co)
        case "share":
            return ShareCatalogObjectEvent(catalogObject: co)
        case "review":
            return ReviewCatalogObjectEvent(catalogObject: co)
        default:
            return nil
        }
    }

    // MARK: - Model Parsers

    private static func lineItemFromDictionary(_ dict: [String: Any]) -> LineItem? {
        let catalogObjectType = dict["catalogObjectType"] as? String ?? ""
        let catalogObjectId = dict["catalogObjectId"] as? String ?? ""
        let quantity = (dict["quantity"] as? NSNumber)?.intValue ?? 0
        let price: NSDecimalNumber = (dict["price"] as? NSNumber).map {
            NSDecimalNumber(string: $0.stringValue)
        } ?? NSDecimalNumber.zero
        let currency = dict["currency"] as? String ?? ""
        let attributes = dict["attributes"] as? [String: Any] ?? [:]

        return LineItem(
            catalogObjectType: catalogObjectType,
            catalogObjectId: catalogObjectId,
            quantity: quantity,
            price: price,
            currency: currency,
            attributes: attributes
        )
    }

    private static func lineItemsFromArray(_ value: Any?) -> [LineItem]? {
        guard let array = value as? [[String: Any]] else { return nil }
        return array.compactMap { lineItemFromDictionary($0) }
    }

    private static func catalogObjectFromDictionary(_ dict: [String: Any]) -> CatalogObject? {
        let type = dict["type"] as? String ?? ""
        let objectId = dict["id"] as? String ?? ""
        let attributes = dict["attributes"] as? [String: Any] ?? [:]
        let relatedCatalogObjects = dict["relatedCatalogObjects"] as? [String: [String]] ?? [:]

        return CatalogObject(
            type: type,
            id: objectId,
            attributes: attributes,
            relatedCatalogObjects: relatedCatalogObjects
        )
    }

    private static func orderFromDictionary(_ dict: [String: Any]) -> Order? {
        let orderId = dict["id"] as? String ?? ""
        let lineItems = lineItemsFromArray(dict["lineItems"]) ?? []
        let totalValue: NSDecimalNumber = (dict["totalValue"] as? NSNumber).map {
            NSDecimalNumber(string: $0.stringValue)
        } ?? NSDecimalNumber.zero
        let currency = dict["currency"] as? String ?? ""
        let attributes = dict["attributes"] as? [String: Any] ?? [:]

        return Order(
            id: orderId,
            lineItems: lineItems,
            totalValue: totalValue,
            currency: currency,
            attributes: attributes
        )
    }
}

// Copyright 2026 Salesforce, Inc
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice,
// this list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
// this list of conditions and the following disclaimer in the documentation
// and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its contributors
// may be used to endorse or promote products derived from this software without
// specific prior written permission.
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

/// A single line item within a cart or order event.
class LineItem {
  final String catalogObjectType;
  final String catalogObjectId;
  final int quantity;
  final double price;
  final String currency;
  final Map<String, dynamic>? attributes;

  const LineItem({
    required this.catalogObjectType,
    required this.catalogObjectId,
    required this.quantity,
    required this.price,
    required this.currency,
    this.attributes,
  });

  Map<String, dynamic> toMap() => {
        'catalogObjectType': catalogObjectType,
        'catalogObjectId': catalogObjectId,
        'quantity': quantity,
        'price': price,
        'currency': currency,
        if (attributes != null) 'attributes': attributes,
      };
}

/// A catalog object for catalog-related events.
class CatalogObject {
  final String type;
  final String id;
  final Map<String, dynamic>? attributes;
  final Map<String, List<String>>? relatedCatalogObjects;

  const CatalogObject({
    required this.type,
    required this.id,
    this.attributes,
    this.relatedCatalogObjects,
  });

  Map<String, dynamic> toMap() => {
        'type': type,
        'id': id,
        if (attributes != null) 'attributes': attributes,
        if (relatedCatalogObjects != null)
          'relatedCatalogObjects': relatedCatalogObjects,
      };
}

/// An order object for order-related events.
class Order {
  final String id;
  final List<LineItem> lineItems;
  final double totalValue;
  final String currency;
  final Map<String, dynamic>? attributes;

  const Order({
    required this.id,
    required this.lineItems,
    required this.totalValue,
    required this.currency,
    this.attributes,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'lineItems': lineItems.map((li) => li.toMap()).toList(),
        'totalValue': totalValue,
        'currency': currency,
        if (attributes != null) 'attributes': attributes,
      };
}

/// Base type for all SFMC events.
///
/// Sealed so the set of event types is exhaustive: every subtype is declared in
/// this library, which lets callers `switch` over an [SFMCEvent] without a
/// fallback case and gets a compile-time error if a new event type is added.
sealed class SFMCEvent {
  String get objType;
  Map<String, dynamic> toMap();
}

/// A custom event with name and optional attributes.
///
/// See [Android Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-Android/javadocs/SFMCSdk/11.0/sfmcsdk/com.salesforce.marketingcloud.sfmcsdk.components.events/index.html)
/// and [iOS Docs](https://salesforce-marketingcloud.github.io/MarketingCloudSDK-iOS/appledocs/SFMCSdk/11.0/Classes/CustomEvent.html).
class CustomEvent extends SFMCEvent {
  @override
  String get objType => 'CustomEvent';
  final String name;
  final Map<String, dynamic>? attributes;

  CustomEvent({required this.name, this.attributes});

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'name': name,
        if (attributes != null) 'attributes': attributes,
      };
}

/// An engagement event.
class EngagementEvent extends SFMCEvent {
  @override
  String get objType => 'EngagementEvent';
  final String name;
  final Map<String, dynamic>? attributes;

  EngagementEvent({required this.name, this.attributes});

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'name': name,
        if (attributes != null) 'attributes': attributes,
      };
}

/// A system event.
class SystemEvent extends SFMCEvent {
  @override
  String get objType => 'SystemEvent';
  final String name;
  final Map<String, dynamic>? attributes;

  SystemEvent({required this.name, this.attributes});

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'name': name,
        if (attributes != null) 'attributes': attributes,
      };
}

/// A cart event with subtype: 'add', 'remove', or 'replace'.
@Deprecated(
    'Use CustomEvent instead with an appropriate event name and attributes.')
class CartEvent extends SFMCEvent {
  @override
  String get objType => 'CartEvent';
  final String subtype;
  final List<LineItem> lineItems;

  CartEvent({required this.subtype, required this.lineItems});

  CartEvent.add(LineItem lineItem)
      : subtype = 'add',
        lineItems = [lineItem];

  CartEvent.remove(LineItem lineItem)
      : subtype = 'remove',
        lineItems = [lineItem];

  CartEvent.replace(this.lineItems) : subtype = 'replace';

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'subtype': subtype,
        'lineItems': lineItems.map((li) => li.toMap()).toList(),
      };
}

/// An order event with subtype: 'purchase', 'preorder', 'cancel', 'ship',
/// 'deliver', 'return', or 'exchange'.
@Deprecated(
    'Use CustomEvent instead with an appropriate event name and attributes.')
class OrderEvent extends SFMCEvent {
  @override
  String get objType => 'OrderEvent';
  final String subtype;
  final Order order;

  OrderEvent({required this.subtype, required this.order});

  OrderEvent.purchase(this.order) : subtype = 'purchase';
  OrderEvent.preorder(this.order) : subtype = 'preorder';
  OrderEvent.cancel(this.order) : subtype = 'cancel';
  OrderEvent.ship(this.order) : subtype = 'ship';
  OrderEvent.deliver(this.order) : subtype = 'deliver';
  OrderEvent.returnOrder(this.order) : subtype = 'return';
  OrderEvent.exchange(this.order) : subtype = 'exchange';

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'subtype': subtype,
        'order': order.toMap(),
      };
}

/// A catalog object event with subtype: 'comment', 'view', 'quickView',
/// 'viewDetail', 'favorite', 'share', or 'review'.
@Deprecated(
    'Use CustomEvent instead with an appropriate event name and attributes.')
class CatalogObjectEvent extends SFMCEvent {
  @override
  String get objType => 'CatalogEvent';
  final String subtype;
  final CatalogObject catalogObject;

  CatalogObjectEvent({required this.subtype, required this.catalogObject});

  CatalogObjectEvent.comment(this.catalogObject) : subtype = 'comment';
  CatalogObjectEvent.view(this.catalogObject) : subtype = 'view';
  CatalogObjectEvent.quickView(this.catalogObject) : subtype = 'quickView';
  CatalogObjectEvent.viewDetail(this.catalogObject) : subtype = 'viewDetail';
  CatalogObjectEvent.favorite(this.catalogObject) : subtype = 'favorite';
  CatalogObjectEvent.share(this.catalogObject) : subtype = 'share';
  CatalogObjectEvent.review(this.catalogObject) : subtype = 'review';

  @override
  Map<String, dynamic> toMap() => {
        'objType': objType,
        'subtype': subtype,
        'catalogObject': catalogObject.toMap(),
      };
}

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

import 'package:flutter_test/flutter_test.dart';
import 'package:sfmc_core/sfmc_core.dart';

void main() {
  group('LineItem.toMap', () {
    test('includes attributes when present', () {
      final map = const LineItem(
        catalogObjectType: 'sku',
        catalogObjectId: 'abc',
        quantity: 2,
        price: 9.99,
        currency: 'USD',
        attributes: {'color': 'red'},
      ).toMap();

      expect(map, {
        'catalogObjectType': 'sku',
        'catalogObjectId': 'abc',
        'quantity': 2,
        'price': 9.99,
        'currency': 'USD',
        'attributes': {'color': 'red'},
      });
    });

    test('omits attributes key entirely when null', () {
      final map = const LineItem(
        catalogObjectType: 'sku',
        catalogObjectId: 'abc',
        quantity: 1,
        price: 1.0,
        currency: 'USD',
      ).toMap();

      expect(map.containsKey('attributes'), isFalse);
    });
  });

  group('CatalogObject.toMap', () {
    test('includes attributes and relatedCatalogObjects when present', () {
      final map = const CatalogObject(
        type: 'product',
        id: 'p1',
        attributes: {'name': 'Widget'},
        relatedCatalogObjects: {
          'related': ['p2', 'p3']
        },
      ).toMap();

      expect(map, {
        'type': 'product',
        'id': 'p1',
        'attributes': {'name': 'Widget'},
        'relatedCatalogObjects': {
          'related': ['p2', 'p3']
        },
      });
    });

    test('omits optional keys when null', () {
      final map = const CatalogObject(type: 'product', id: 'p1').toMap();

      expect(map.keys, ['type', 'id']);
    });
  });

  group('Order.toMap', () {
    test('serializes nested line items', () {
      final order = const Order(
        id: 'order-1',
        lineItems: [
          LineItem(
            catalogObjectType: 'sku',
            catalogObjectId: 'p1',
            quantity: 1,
            price: 5.0,
            currency: 'USD',
          ),
        ],
        totalValue: 5.0,
        currency: 'USD',
      );

      final map = order.toMap();

      expect(map['id'], 'order-1');
      expect(map['lineItems'], [
        {
          'catalogObjectType': 'sku',
          'catalogObjectId': 'p1',
          'quantity': 1,
          'price': 5.0,
          'currency': 'USD',
        },
      ]);
      expect(map['totalValue'], 5.0);
      expect(map.containsKey('attributes'), isFalse);
    });
  });

  group('CustomEvent.toMap', () {
    test('sets objType and includes attributes when present', () {
      final map =
          CustomEvent(name: 'viewed_item', attributes: {'sku': 'abc'}).toMap();

      expect(map, {
        'objType': 'CustomEvent',
        'name': 'viewed_item',
        'attributes': {'sku': 'abc'},
      });
    });

    test('omits attributes when null', () {
      final map = CustomEvent(name: 'app_opened').toMap();

      expect(map, {'objType': 'CustomEvent', 'name': 'app_opened'});
    });
  });

  group('EngagementEvent.toMap', () {
    test('sets objType', () {
      final map = EngagementEvent(name: 'engaged').toMap();

      expect(map['objType'], 'EngagementEvent');
      expect(map['name'], 'engaged');
    });
  });

  group('SystemEvent.toMap', () {
    test('sets objType', () {
      final map = SystemEvent(name: 'crash').toMap();

      expect(map['objType'], 'SystemEvent');
      expect(map['name'], 'crash');
    });
  });

  group('CartEvent', () {
    const lineItem = LineItem(
      catalogObjectType: 'sku',
      catalogObjectId: 'p1',
      quantity: 1,
      price: 1.0,
      currency: 'USD',
    );

    test('.add sets subtype and a single-item list', () {
      // ignore: deprecated_member_use_from_same_package
      final event = CartEvent.add(lineItem);

      expect(event.subtype, 'add');
      expect(event.lineItems, [lineItem]);
      expect(event.toMap()['objType'], 'CartEvent');
    });

    test('.remove sets subtype', () {
      // ignore: deprecated_member_use_from_same_package
      expect(CartEvent.remove(lineItem).subtype, 'remove');
    });

    test('.replace sets subtype and passes the full list through', () {
      // ignore: deprecated_member_use_from_same_package
      final event = CartEvent.replace([lineItem, lineItem]);

      expect(event.subtype, 'replace');
      expect(event.lineItems, hasLength(2));
    });
  });

  group('OrderEvent', () {
    const order = Order(
      id: 'o1',
      lineItems: [],
      totalValue: 0,
      currency: 'USD',
    );

    test('each named constructor sets the matching subtype', () {
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.purchase(order).subtype, 'purchase');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.preorder(order).subtype, 'preorder');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.cancel(order).subtype, 'cancel');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.ship(order).subtype, 'ship');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.deliver(order).subtype, 'deliver');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.returnOrder(order).subtype, 'return');
      // ignore: deprecated_member_use_from_same_package
      expect(OrderEvent.exchange(order).subtype, 'exchange');
    });

    test('toMap nests the order', () {
      // ignore: deprecated_member_use_from_same_package
      final map = OrderEvent.purchase(order).toMap();

      expect(map['objType'], 'OrderEvent');
      expect(map['subtype'], 'purchase');
      expect(map['order'], order.toMap());
    });
  });

  group('CatalogObjectEvent', () {
    const catalogObject = CatalogObject(type: 'product', id: 'p1');

    test('each named constructor sets the matching subtype', () {
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.comment(catalogObject).subtype, 'comment');
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.view(catalogObject).subtype, 'view');
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.quickView(catalogObject).subtype, 'quickView');
      // ignore: deprecated_member_use_from_same_package
      expect(
          CatalogObjectEvent.viewDetail(catalogObject).subtype, 'viewDetail');
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.favorite(catalogObject).subtype, 'favorite');
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.share(catalogObject).subtype, 'share');
      // ignore: deprecated_member_use_from_same_package
      expect(CatalogObjectEvent.review(catalogObject).subtype, 'review');
    });

    test('toMap uses objType "CatalogEvent" and nests the catalog object', () {
      // ignore: deprecated_member_use_from_same_package
      final map = CatalogObjectEvent.view(catalogObject).toMap();

      expect(map['objType'], 'CatalogEvent');
      expect(map['subtype'], 'view');
      expect(map['catalogObject'], catalogObject.toMap());
    });
  });
}

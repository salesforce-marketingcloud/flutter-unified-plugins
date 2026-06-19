/*
 * Copyright 2026 Salesforce, Inc.
 *
 * Redistribution and use in source and binary forms, with or without modification,
 * are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice, this
 *    list of conditions and the following disclaimer.
 *
 * 2. Redistributions in binary form must reproduce the above copyright notice,
 *    this list of conditions and the following disclaimer in the documentation
 *    and/or other materials provided with the distribution.
 *
 * 3. Neither the name of the copyright holder nor the names of its contributors
 *    may be used to endorse or promote products derived from this software without
 *    specific prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
 * ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 * WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.
 * IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT,
 * INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
 * BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
 * DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
 * LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE
 * OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
 * ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */
package com.salesforce.marketingcloud.flutter.core

import com.salesforce.marketingcloud.sfmcsdk.components.events.CartEvent
import com.salesforce.marketingcloud.sfmcsdk.components.events.CatalogEvent
import com.salesforce.marketingcloud.sfmcsdk.components.events.CatalogObject
import com.salesforce.marketingcloud.sfmcsdk.components.events.Event
import com.salesforce.marketingcloud.sfmcsdk.components.events.EventManager
import com.salesforce.marketingcloud.sfmcsdk.components.events.LineItem
import com.salesforce.marketingcloud.sfmcsdk.components.events.Order
import com.salesforce.marketingcloud.sfmcsdk.components.events.OrderEvent

object EventUtility {

    fun toEvent(map: Map<String, Any>): Event? {
        val objType = map["objType"] as? String ?: return null

        return when (objType) {
            "EventManager" -> {
                val name = map["name"] as? String ?: return null
                val attributes = readAnyAttributes(map, "attributes")
                EventManager.customEvent(name, attributes)
            }
            // ApplicationEvent, IdentityEvent and BillingEvent are SDK-internal events that the
            // SDK emits itself — clients must not be able to track them. They are intentionally
            // not handled here so they fall through to `else -> null` and the caller receives an
            // INVALID_EVENT error (matching iOS, which never supported these objTypes).
            "EngagementEvent" -> buildCategoryEvent(map, Event.Category.ENGAGEMENT)
            "SystemEvent" -> buildCategoryEvent(map, Event.Category.SYSTEM)
            "CustomEvent" -> buildCategoryEvent(map, Event.Category.CUSTOM)

            "CartEvent" -> {
                val subtype = map["subtype"] as? String
                val items = readLineItems(map)
                when (subtype) {
                    "add" -> {
                        val first = items.firstOrNull() ?: return null
                        CartEvent.add(toLineItem(first))
                    }
                    "remove" -> {
                        val first = items.firstOrNull() ?: return null
                        CartEvent.remove(toLineItem(first))
                    }
                    "replace" -> CartEvent.replace(items.map { toLineItem(it) })
                    else -> null
                }
            }

            "OrderEvent" -> {
                val subtype = map["subtype"] as? String
                @Suppress("UNCHECKED_CAST")
                val orderMap = map["order"] as? Map<String, Any> ?: return null
                val order = toOrder(orderMap)
                when (subtype) {
                    "purchase" -> OrderEvent.purchase(order)
                    "preorder" -> OrderEvent.preorder(order)
                    "cancel" -> OrderEvent.cancel(order)
                    "ship" -> OrderEvent.ship(order)
                    "deliver" -> OrderEvent.deliver(order)
                    "return" -> OrderEvent.returnOrder(order)
                    "exchange" -> OrderEvent.exchange(order)
                    else -> null
                }
            }

            "CatalogEvent" -> {
                val subtype = map["subtype"] as? String
                @Suppress("UNCHECKED_CAST")
                val catalogMap = map["catalogObject"] as? Map<String, Any> ?: return null
                val catalogObject = toCatalogObject(catalogMap)
                when (subtype) {
                    "view" -> CatalogEvent.view(catalogObject)
                    "viewDetail" -> CatalogEvent.viewDetail(catalogObject)
                    "favorite" -> CatalogEvent.favorite(catalogObject)
                    "comment" -> CatalogEvent.comment(catalogObject)
                    "quickView" -> CatalogEvent.quickView(catalogObject)
                    "review" -> CatalogEvent.review(catalogObject)
                    "share" -> CatalogEvent.share(catalogObject)
                    else -> null
                }
            }

            else -> null
        }
    }

    private fun buildCategoryEvent(map: Map<String, Any>, category: Event.Category): Event? {
        val name = map["name"] as? String ?: return null
        val attributes = readAnyAttributes(map, "attributes")
        return EventManager.customEvent(name, attributes, Event.Producer.CUSTOMER_APP, category)
    }

    @Suppress("UNCHECKED_CAST")
    private fun readLineItems(map: Map<String, Any>): List<Map<String, Any>> {
        return map["lineItems"] as? List<Map<String, Any>> ?: listOf()
    }

    private fun toLineItem(map: Map<String, Any>): LineItem {
        val catalogObjectType = map["catalogObjectType"] as? String ?: ""
        val catalogObjectId = map["catalogObjectId"] as? String ?: ""
        val quantity = (map["quantity"] as? Number)?.toInt() ?: 0
        val price = (map["price"] as? Number)?.toDouble()
        val currency = map["currency"] as? String
        val attributes = readAnyAttributes(map, "attributes")
        return LineItem(catalogObjectType, catalogObjectId, quantity, price, currency, attributes)
    }

    private fun toOrder(map: Map<String, Any>): Order {
        val id = map["id"] as? String ?: ""
        @Suppress("UNCHECKED_CAST")
        val lineItemMaps = map["lineItems"] as? List<Map<String, Any>> ?: listOf()
        val lineItems = lineItemMaps.map { toLineItem(it) }
        val totalValue = (map["totalValue"] as? Number)?.toDouble()
        val currency = map["currency"] as? String
        val attributes = readAnyAttributes(map, "attributes")
        return Order(id, lineItems, totalValue, currency, attributes)
    }

    private fun toCatalogObject(map: Map<String, Any>): CatalogObject {
        val type = map["type"] as? String ?: ""
        val id = map["id"] as? String ?: ""
        val attributes = readAnyAttributes(map, "attributes")
        val relatedCatalogObjects = readRelatedCatalogObjects(map, "relatedCatalogObjects")
        return CatalogObject(type, id, attributes, relatedCatalogObjects)
    }

    private fun readAnyAttributes(map: Map<String, Any>, key: String): Map<String, Any> {
        @Suppress("UNCHECKED_CAST")
        val attrMap = map[key] as? Map<String, Any> ?: return mapOf()
        val result = mutableMapOf<String, Any>()
        for ((k, v) in attrMap) {
            when (v) {
                is String, is Boolean, is Number -> result[k] = v
            }
        }
        return result
    }

    private fun readRelatedCatalogObjects(map: Map<String, Any>, key: String): Map<String, List<String>> {
        @Suppress("UNCHECKED_CAST")
        val relatedMap = map[key] as? Map<String, Any> ?: return mapOf()
        val result = mutableMapOf<String, List<String>>()
        for ((k, v) in relatedMap) {
            @Suppress("UNCHECKED_CAST")
            val list = v as? List<String> ?: continue
            result[k] = list
        }
        return result
    }
}

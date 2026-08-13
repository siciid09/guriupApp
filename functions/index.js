/**
 * GURIUP - MASTER BACKEND CLOUD FUNCTIONS (2026 Edition)
 * Features: High-Priority Notifications, Chat, Analytics, Auto-Zero Expiry, & Scheduled Marketing.
 */

const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { logger } = require("firebase-functions");
const admin = require("firebase-admin");

if (!admin.apps.length) {
    admin.initializeApp();
}

// ==========================================
// 1. HIGH-PRIORITY: CHAT & UNREAD COUNTERS
// ==========================================
exports.onChatMessageCreated = onDocumentCreated("chats/{chatId}/messages/{messageId}", async (event) => {
    const messageData = event.data.data();
    const { chatId } = event.params;
    const senderId = messageData.senderId;

    const chatRef = admin.firestore().collection("chats").doc(chatId);
    const chatDoc = await chatRef.get();
    if (!chatDoc.exists) return;

    const chatData = chatDoc.data();
    const recipientId = (chatData.participants || []).find((id) => id !== senderId);
    if (!recipientId) return;

    // Update Inbox UI and increment unread badge
    await chatRef.update({
        lastMessageText: messageData.text,
        lastMessageTimestamp: messageData.timestamp,
        lastMessageSenderId: senderId,
        [`unreadCount_${recipientId}`]: admin.firestore.FieldValue.increment(1),
    });

    const userDoc = await admin.firestore().collection("users").doc(recipientId).get();
    const token = userDoc.exists ? userDoc.data().fcmToken : null;
    if (token) {
        try {
            await admin.messaging().send({
                token: token,
                notification: { 
                    title: chatData.participantNames?.[senderId] || "New Message", 
                    body: messageData.text 
                },
                data: { type: "chat_message", chatId: chatId },
            });
        } catch (error) {
            logger.error("Failed to send FCM notification:", error);
        }
    }
});

// ============================================================================
// 2. THE AUTO-SWEEP: NIGHTLY EXPIRATION CHECK
// ============================================================================
exports.dailyExpirationSweep = onSchedule("0 0 * * *", async (event) => {
    const now = admin.firestore.Timestamp.now();
    const db = admin.firestore();

    // Find all users whose expiry date has passed (Firestore multiple inequality fix)
    const expiredUsers = await db.collection("users")
        .where("planExpiryDate", "<", now)
        .get();

    if (expiredUsers.empty) {
        logger.log("Auto-Sweep: No expired subscriptions found today.");
        return;
    }

    const batch = db.batch();
    for (const userDoc of expiredUsers.docs) {
        // Skip users who are already on the free tier
        if (userDoc.data().planTier === "free") continue;

        const userId = userDoc.id;
        
        // 1. Zero-out the User profile
        batch.update(userDoc.ref, { planTier: "free", agentVerified: false });

        // 2. Zero-out all Properties (Hide from Map and Premium Sliders)
        const props = await db.collection("property").where("agentId", "==", userId).get();
        props.forEach(d => batch.update(d.ref, { planTier: "free", agentVerified: false, featured: false }));

        // 3. Zero-out all Hotels AND their sub-collections
        const hotels = await db.collection("hotels").where("hotelAdminId", "==", userId).get();
        for (const hotelDoc of hotels.docs) {
            batch.update(hotelDoc.ref, { planTier: "free", featured: false });

            // Zero-out Rooms
            const rooms = await hotelDoc.ref.collection("rooms").get();
            rooms.forEach(r => batch.update(r.ref, { planTier: "free" }));

            // Zero-out Restaurants
            const restaurants = await hotelDoc.ref.collection("restaurants").get();
            restaurants.forEach(rest => batch.update(rest.ref, { planTier: "free" }));
        }
    }
    
    await batch.commit();
    logger.log(`Auto-Sweep Complete: Downgraded ${expiredUsers.size} accounts and cascaded changes to all listings, rooms, and restaurants.`);
});

// ==========================================
// 3. MARKETING: UPGRADE REMINDERS (Every 4 Days)
// ==========================================
exports.sendUpgradeReminders = onSchedule("0 9 */4 * *", async (event) => {
    const db = admin.firestore();
    const freeUsers = await db.collection("users").where("planTier", "==", "free").get();
    
    const messages = [];
    freeUsers.forEach(doc => {
        const token = doc.data().fcmToken;
        if (token) {
            messages.push({
                token: token,
                notification: {
                    title: "🚀 Boost Your Business | Kor u qaad Ganacsigaaga",
                    body: "Upgrade to PRO: Get Verified and appear at the top!",
                },
            });
        }
    });

    for (let i = 0; i < messages.length; i += 500) {
        await admin.messaging().sendEach(messages.slice(i, i + 500));
    }
});

// ==========================================
// 4. ANALYTICS: VIEWS & SEARCHES
// ==========================================
exports.onListingViewed = onDocumentCreated("analytics_views/{viewId}", async (event) => {
    const { listingId, listingType } = event.data.data();
    const coll = listingType === 'hotel' ? 'hotels' : 'property';
    await admin.firestore().collection(coll).doc(listingId).update({
        viewCount: admin.firestore.FieldValue.increment(1),
        lastViewedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
});

exports.onSearchLogged = onDocumentCreated("analytics_searches/{searchId}", async (event) => {
    const { query } = event.data.data();
    await admin.firestore().collection("analytics_global").doc("search_stats").set({
        [`term_${query.toLowerCase()}`]: admin.firestore.FieldValue.increment(1),
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
});

// ==========================================
// 5. SYSTEM: BOOKINGS & SMART NOTIFICATIONS
// ==========================================
exports.onBookingStatusChange = onDocumentUpdated("bookings/{bookingId}", async (event) => {
    const dataBefore = event.data.before.data();
    const dataAfter = event.data.after.data();

    if (dataBefore.paymentStatus !== "approved" && dataAfter.paymentStatus === "approved") {
        const userDoc = await admin.firestore().collection("users").doc(dataAfter.userId).get();
        const token = userDoc.data()?.fcmToken;
        if (token) {
            await admin.messaging().send({
                token: token,
                notification: { 
                    title: "✅ Boosinkii waa la xaqiijiyey!", 
                    body: `Dalabkaagii "${dataAfter.hotelName}" waa la aqbalay.` 
                },
            });
        }
    }
});

exports.onPriceDrop = onDocumentUpdated("property/{id}", async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    if (!before.hasDiscount && after.hasDiscount) {
        await admin.messaging().send({
            topic: "discounts",
            notification: { title: "💸 Qiimo Dhimis!", body: `Guriga "${after.title}" qiimihiisii hoos ayaa loo dhigay!` },
        });
    }
});

// ==========================================
// 6. SYSTEM: SMART 3-DAY DIGEST & MARKETING
// ==========================================
exports.threeDayNewListingsDigest = onSchedule("0 17 */3 * *", async (event) => { 
    // Runs at 17:00 (5:00 PM) every 3 days
    const db = admin.firestore();
    
    // Look back exactly 3 days (72 hours)
    const threeDaysAgo = admin.firestore.Timestamp.fromDate(new Date(Date.now() - 3 * 24 * 60 * 60 * 1000));

    // Count new properties
    const newPropsSnap = await db.collection("property").where("createdAt", ">=", threeDaysAgo).count().get();
    const propCount = newPropsSnap.data().count;

    // Count new hotels
    const newHotelsSnap = await db.collection("hotels").where("createdAt", ">=", threeDaysAgo).count().get();
    const hotelCount = newHotelsSnap.data().count;

    // If absolutely nothing was added in 3 days, stay silent.
    if (propCount === 0 && hotelCount === 0) return;

    // Build the marketing message
    let title = "🔍 Looking for a hotel or property today?";
    let body = "";

    if (propCount > 0 && hotelCount > 0) {
        body = `🔥 Great news! ${propCount} new properties and ${hotelCount} new hotels have been added to GuriUp. Open the app to explore now!`;
    } else if (propCount > 0) {
        body = `🔥 Great news! ${propCount} new properties have just been added to GuriUp. Open the app to find your dream home!`;
    } else if (hotelCount > 0) {
        body = `🔥 Great news! ${hotelCount} new hotels have just been added to GuriUp. Open the app to book your next stay!`;
    }

    // Send the notification to all users subscribed to "new_listings"
    await admin.messaging().send({
        topic: "new_listings", 
        notification: { 
            title: title, 
            body: body 
        },
        data: {
            type: "marketing_digest"
        }
    });

    logger.log(`3-Day digest sent. Props: ${propCount}, Hotels: ${hotelCount}`);
});

// ============================================================================
// 7. THE PROPAGATORS (Subscription & Profile Synchronization)
// ============================================================================

exports.syncUserSubscription = onDocumentUpdated("users/{userId}", async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const userId = event.params.userId;

    // Only run if the plan actually changed
    if (before.planTier === after.planTier) return null;

    const batch = admin.firestore().batch();

    try {
        // 1. Update Properties
        const propsSnap = await admin.firestore().collection('property').where('agentId', '==', userId).get();
        propsSnap.forEach(doc => batch.update(doc.ref, { planTier: after.planTier }));

        // 2. Update Hotels AND their Subcollections
        const hotelsSnap = await admin.firestore().collection('hotels').where('hotelAdminId', '==', userId).get();
        for (const hotelDoc of hotelsSnap.docs) {
            batch.update(hotelDoc.ref, { planTier: after.planTier });

            const roomsSnap = await hotelDoc.ref.collection('rooms').get();
            roomsSnap.forEach(room => batch.update(room.ref, { planTier: after.planTier }));

            const restsSnap = await hotelDoc.ref.collection('restaurants').get();
            restsSnap.forEach(rest => batch.update(rest.ref, { planTier: after.planTier }));
        }

        await batch.commit();
        logger.info(`Successfully synced planTier:${after.planTier} for user ${userId}`);
    } catch (error) {
        logger.error(`Error syncing subscription:`, error);
    }
});

exports.syncAgentProfile = onDocumentUpdated("agents/{agentId}", async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const agentId = event.params.agentId;

    if (before.agencyName === after.agencyName && before.phone === after.phone) return null;

    const batch = admin.firestore().batch();
    try {
        const propsSnap = await admin.firestore().collection('property')
            .where('agentId', '==', agentId).get();
        
        propsSnap.forEach(doc => {
            batch.update(doc.ref, { 
                agentName: after.agencyName, 
                contactPhone: after.phone 
            });
        });

        await batch.commit();
    } catch (error) {
        logger.error("Error syncing agent profile:", error);
    }
});


// ============================================================================
// 8. THE TRAFFIC CONTROLLERS (Capacity Booking & Double-Booking Prevention)
// ============================================================================

exports.blockRoomDatesOnConfirm = onDocumentUpdated("bookings/{bookingId}", async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();

    // Only trigger when status changes FROM pending TO confirmed
    if (before.paymentStatus !== 'confirmed' && after.paymentStatus === 'confirmed') {
        try {
            const checkIn = after.checkInDate.toDate();
            const checkOut = after.checkOutDate.toDate();
            
            const roomRef = admin.firestore().doc(`hotels/${after.hotelId}/rooms/${after.roomId}`);
            
            // Build the dynamic map updates for capacity tracking
            let updates = {};
            for (let d = new Date(checkIn); d <= checkOut; d.setDate(d.getDate() + 1)) {
                const dateKey = d.toISOString().split('T')[0]; // Format: YYYY-MM-DD
                updates[`dailyBookings.${dateKey}`] = admin.firestore.FieldValue.increment(1);
            }

            await roomRef.update(updates);
            logger.info(`Incremented capacity bookings for room ${after.roomId}`);
        } catch (error) {
            logger.error("Error blocking room dates:", error);
        }
    }
});


// ============================================================================
// 9. THE COMMUNICATORS (Real-Time Push Notifications)
// ============================================================================

exports.notifyAdminOnNewBooking = onDocumentCreated("bookings/{bookingId}", async (event) => {
    const booking = event.data.data();
    
    try {
        const hotelSnap = await admin.firestore().collection('hotels').doc(booking.hotelId).get();
        if (!hotelSnap.exists) return null;
        
        const adminId = hotelSnap.data().hotelAdminId;
        
        const adminUserSnap = await admin.firestore().collection('users').doc(adminId).get();
        const fcmToken = adminUserSnap.exists ? adminUserSnap.data().fcmToken : null;

        await admin.firestore().collection('notifications').add({
            userId: adminId,
            title: "New Booking Request! 🛎️",
            body: `${booking.userName} requested a room for ${booking.adults} adults.`,
            type: "bookingConfirmation",
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            isRead: false,
            bookingId: event.params.bookingId
        });

        if (fcmToken) {
            await admin.messaging().send({
                token: fcmToken,
                notification: { 
                    title: "New Booking Request! 🛎️", 
                    body: `${booking.userName} wants to book ${booking.roomName}. Open app to approve.` 
                }
            });
        }
    } catch (error) {
        logger.error("Error notifying admin:", error);
    }
});

exports.notifyGuestOnApproval = onDocumentUpdated("bookings/{bookingId}", async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();

    if (before.paymentStatus !== 'confirmed' && after.paymentStatus === 'confirmed') {
        try {
            const userSnap = await admin.firestore().collection('users').doc(after.userId).get();
            const fcmToken = userSnap.exists ? userSnap.data().fcmToken : null;

            await admin.firestore().collection('notifications').add({
                userId: after.userId,
                title: "Booking Confirmed! ✅",
                body: `Your stay at ${after.hotelName} has been approved by the host.`,
                type: "bookingApproved",
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
                isRead: false,
                hotelId: after.hotelId
            });

            if (fcmToken) {
                await admin.messaging().send({
                    token: fcmToken,
                    notification: { 
                        title: "Booking Confirmed! ✅", 
                        body: `Pack your bags! Your stay at ${after.hotelName} is confirmed.` 
                    }
                });
            }
        } catch (error) {
            logger.error("Error notifying guest:", error);
        }
    }
});


// ============================================================================
// 10. THE AUDITORS (Database Cleanup & Maintenance)
// ============================================================================

// ✅ FIX 1: Enforce Plan Expiry (Reverts users to free tier when their time is up)
exports.enforcePlanExpiry = onSchedule("every day 01:00", async (event) => {
    try {
        const now = admin.firestore.Timestamp.now();

        // Query users whose expiry date has passed. 
        // We evaluate 'planTier !== free' locally to prevent Firebase multiple-inequality query crashes.
        const snapshot = await admin.firestore().collection('users')
            .where('planExpiryDate', '<', now)
            .get();

        if (snapshot.empty) {
            logger.info("No plans to expire today.");
            return null;
        }

        const batch = admin.firestore().batch();
        let expiredCount = 0;

        snapshot.forEach(doc => {
            const data = doc.data();
            // Only downgrade if they aren't already free and aren't permanent admins
            if (data.planTier !== 'free' && data.planTier !== 'admin') {
                batch.update(doc.ref, {
                    planTier: 'free',
                    systemNote: 'Automatically downgraded due to plan expiry.'
                });
                expiredCount++;
            }
        });

        if (expiredCount > 0) {
            await batch.commit();
            logger.info(`Successfully downgraded ${expiredCount} expired subscriptions to free.`);
        } else {
            logger.info("No active premium plans needed downgrading.");
        }
    } catch (error) {
        logger.error("Error running subscription expiry:", error);
    }
});

// ✅ FIX 2: Cancel old bookings AND release the room inventory back into the market
exports.autoExpireOldBookings = onSchedule("every day 00:00", async (event) => {
    try {
        const fourDaysAgo = new Date();
        fourDaysAgo.setDate(fourDaysAgo.getDate() - 4); 
        
        const snapshot = await admin.firestore().collection('bookings')
            .where('createdAt', '<', admin.firestore.Timestamp.fromDate(fourDaysAgo))
            .get();

        if (snapshot.empty) {
            logger.info("No expired bookings found today.");
            return null;
        }

        const batch = admin.firestore().batch();
        let expiredCount = 0;
        
        snapshot.forEach(doc => {
            const data = doc.data();
            if (data.paymentStatus === 'pending') {
                // 1. Cancel the booking
                batch.update(doc.ref, { 
                    paymentStatus: 'cancelled',
                    systemNote: 'Auto-cancelled due to 4-day inactivity.'
                });

                // 2. Release room inventory back to the dailyBookings map
                const hotelId = data.hotelId;
                const roomId = data.roomId;
                const checkInDate = data.checkInDate ? data.checkInDate.toDate() : null;
                const checkOutDate = data.checkOutDate ? data.checkOutDate.toDate() : null;
                const roomsBooked = data.roomsBooked || 1;

                if (hotelId && roomId && checkInDate && checkOutDate) {
                    const roomRef = admin.firestore()
                        .collection('hotels')
                        .doc(hotelId)
                        .collection('rooms')
                        .doc(roomId);

                    let currentDate = new Date(checkInDate);
                    const endDate = new Date(checkOutDate);
                    const updates = {};

                    // Iterate through the exact dates of the booking and decrement the load
                    while (currentDate < endDate) {
                        const dateString = currentDate.toISOString().split('T')[0];
                        // FieldValue.increment with a negative number safely decrements the map
                        updates[`dailyBookings.${dateString}`] = admin.firestore.FieldValue.increment(-roomsBooked);
                        currentDate.setDate(currentDate.getDate() + 1);
                    }

                    if (Object.keys(updates).length > 0) {
                        batch.update(roomRef, updates);
                    }
                }
                expiredCount++;
            }
        });

        if (expiredCount > 0) {
            await batch.commit();
        }
        logger.info(`Auto-cancelled ${expiredCount} expired bookings and released room inventory.`);
    } catch (error) {
        logger.error("Error running auto-archiver:", error);
    }
});
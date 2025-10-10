// Complete and corrected index.js for guriup functions
const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { logger } = require("firebase-functions");
const admin = require("firebase-admin");

// Initialize the Firebase Admin SDK
admin.initializeApp();

/**
 * 1. Notifies all users about a new property listing (V2 Syntax).
 */
exports.onNewPropertyCreated = onDocumentCreated("property/{propertyId}", async (event) => {
  const snap = event.data;
  if (!snap) {
    logger.log("No data associated with the event");
    return;
  }
  const propertyData = snap.data();
  const propertyId = event.params.propertyId;

  if (propertyData.status === "sold") {
    logger.log("New property is already sold. No notification sent.");
    return;
  }

  logger.log("New property created:", propertyData.title);
  const payload = {
    notification: {
      title: "🏡 Guri Cusub!",
      body: `Guri nooca ${propertyData.type} ah ayaa diyaar u ah ${propertyData.isForSale ? "iib" : "kiro"} magaalada ${propertyData.location.city}!`,
      sound: "default",
    },
    data: {
      "propertyId": propertyId,
      "click_action": "FLUTTER_NOTIFICATION_CLICK",
      "type": "new_listing", // Added for client-side routing
    },
  };
  const topic = "new_listings";
  try {
    const response = await admin.messaging().sendToTopic(topic, payload);
    logger.log("Successfully sent new property notification:", response);
  } catch (error) {
    logger.error("Error sending new property notification:", error);
  }
});

/**
 * 2. Notifies users about a new discount (V2 Syntax).
 */
exports.onPropertyUpdateForDiscount = onDocumentUpdated("property/{propertyId}", async (event) => {
  const snap = event.data;
  if (!snap) {
    logger.log("No data associated with the event");
    return;
  }
  const dataBefore = snap.before.data();
  const dataAfter = snap.after.data();
  const propertyId = event.params.propertyId;

  if (dataBefore.hasDiscount === false && dataAfter.hasDiscount === true) {
    logger.log("Discount added for property:", dataAfter.title);
    const payload = {
      notification: {
        title: "💸 Qiimo Dhimis!",
        body: `Qiimaha guriga "${dataAfter.title}" waa la dhimay! Hadda fiiri.`,
        sound: "default",
      },
      data: {
        "propertyId": propertyId,
        "click_action": "FLUTTER_NOTIFICATION_CLICK",
        "type": "price_drop", // Added for client-side routing
      },
    };
    const topic = "discounts";
    try {
      const response = await admin.messaging().sendToTopic(topic, payload);
      logger.log("Successfully sent discount notification:", response);
    } catch (error) {
      logger.error("Error sending discount notification:", error);
    }
  }
});

/**
 * 3. Notifies user when their booking is approved (V2 Syntax).
 */
exports.onBookingStatusChange = onDocumentUpdated("bookings/{bookingId}", async (event) => {
  // This function remains unchanged.
  const snap = event.data;
  if (!snap) {
    logger.log("No data associated with the event");
    return;
  }
  const dataBefore = snap.before.data();
  const dataAfter = snap.after.data();
  const bookingId = event.params.bookingId;

  if (dataBefore.paymentStatus !== "approved" && dataAfter.paymentStatus === "approved") {
    const userId = dataAfter.userId;
    if (!userId) {
      logger.error("Booking is missing a userId. Cannot send notification.");
      return;
    }
    const userDoc = await admin.firestore().collection("users").doc(userId).get();
    const fcmToken = userDoc.data()?.fcmToken;

    if (!fcmToken) {
      logger.error(`User ${userId} does not have an FCM token.`);
      return;
    }
    const payload = {
      notification: {
        title: "✅ Booking Approved!",
        body: `Your booking for "${dataAfter.roomName}" at "${dataAfter.hotelName}" has been confirmed.`,
        sound: "default",
      },
      data: {
        "bookingId": bookingId,
        "click_action": "FLUTTER_NOTIFICATION_CLICK",
        "type": "booking_approved",
      },
    };
    try {
      const response = await admin.messaging().sendToDevice(fcmToken, payload);
      logger.log("Successfully sent booking approval notification:", response);
    } catch (error) {
      logger.error("Error sending booking approval notification:", error);
    }
  }
});


/**
 * 4. Updates the chat document AND sends a push notification to the recipient.
 */
exports.onChatMessageCreated = onDocumentCreated("chats/{chatId}/messages/{messageId}", async (event) => {
  const snap = event.data;
  if (!snap) {
    logger.log("No data associated with the event");
    return;
  }
  const messageData = snap.data();
  const chatId = event.params.chatId;
  const senderId = messageData.senderId;

  const chatRef = admin.firestore().collection("chats").doc(chatId);
  const chatDoc = await chatRef.get();
  if (!chatDoc.exists) {
    logger.log(`Chat document ${chatId} not found.`);
    return;
  }

  const chatData = chatDoc.data();
  const participants = chatData.participants || [];
  const recipientId = participants.find((id) => id !== senderId);

  if (!recipientId) {
    logger.log("Could not determine recipient ID.");
    return;
  }

  // Part 1: Update the chat document for the inbox UI
  const updatePayload = {
    lastMessageText: messageData.text,
    lastMessageTimestamp: messageData.timestamp,
    lastMessageSenderId: senderId,
    [`unreadCount_${recipientId}`]: admin.firestore.FieldValue.increment(1),
  };

  try {
    await chatRef.update(updatePayload);
    logger.log(`Successfully updated chat ${chatId} for recipient ${recipientId}.`);
  } catch (error) {
    logger.error(`Error updating chat document ${chatId}:`, error);
  }

  // Part 2: Send a push notification to the recipient
  try {
    const userDoc = await admin.firestore().collection("users").doc(recipientId).get();
    if (!userDoc.exists) {
      logger.log(`Recipient user document ${recipientId} not found.`);
      return;
    }
    // --- FIX: Use optional chaining (?.) for safety. This prevents a crash if the user document exists but has no data. ---
    const recipientToken = userDoc.data()?.fcmToken;
    const senderName = chatData.participantNames[senderId] || "New Message";

    if (recipientToken) {
      const notificationPayload = {
        notification: {
          title: senderName, // e.g., "Garaad Real Estate"
          body: messageData.text, // The actual message content
          sound: "default",
        },
        data: {
          "click_action": "FLUTTER_NOTIFICATION_CLICK",
          "type": "chat_message",
          "chatId": chatId,
          "senderId": senderId, 
          "senderName": senderName,
        },
      };

      await admin.messaging().sendToDevice(recipientToken, notificationPayload);
      logger.log(`Successfully sent chat notification to ${recipientId}.`);
    } else {
      logger.log(`Recipient ${recipientId} does not have an FCM token.`);
    }
  } catch (error) {
    logger.error(`Error sending chat notification for chat ${chatId}:`, error);
  }
});

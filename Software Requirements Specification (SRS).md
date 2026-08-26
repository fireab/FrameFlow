# **Software Requirements Specification (SRS)**

## **Project: FrameFlow (Time-Locked Progress Tracker)**

**Version:** 1.3

**Date:** August 23, 2026

## **1\. Introduction**

### **1.1 Purpose**

The purpose of this document is to define the software requirements for **FrameFlow**, a personal mobile application designed to track gym and fitness progress through time-locked photographs. This document outlines the system architecture, functional features, and non-functional constraints required to build a serverless, highly private, offline-first application.

### **1.2 Scope**

FrameFlow is a personal utility app built in Flutter. Its primary hook is behavioral psychology: users are reminded to hit the gym and take progress photos. These photos are immediately encrypted, uploaded to a private Telegram channel, and locked until a user-configured schedule allows viewing. The system uses the Telegram Bot API as a headless, free, unlimited storage backend, eliminating the need for a traditional database or application server.

### **1.3 Definitions and Acronyms**

* **BYOT:** Bring Your Own Token (User provides their own Telegram Bot API token).  
* **AES-256:** Advanced Encryption Standard (used for client-side image encryption).  
* **ObjectBox/SQLite:** Local NoSQL/SQL database for offline caching and metadata storage.  
* **Sync Queue:** Background service managing offline-to-online data transfers.

## **2\. Overall Description**

### **2.1 Product Perspective**

The application operates entirely on the client side (mobile device) and interfaces directly with the Telegram Bot API via HTTPS. There is no intermediate backend server.

### **2.2 Operating Environment**

* **OS:** iOS and Android (via Flutter framework).  
* **Backend:** Telegram Bot API (api.telegram.org).  
* **Local Storage:** Encrypted mobile keystore (for API tokens and AES keys) and local file system/database (for metadata and offline queue).

### **2.3 Design and Implementation Constraints**

1. **Telegram getFile Limit:** The app must download files using the standard Bot API, which imposes a strict 20 MB limit per file. All images must be compressed before encryption to guarantee they remain under this threshold.  
2. **No Server-Side Compute:** All cron jobs, scheduling, and notifications must be handled by the mobile OS.  
3. **Privacy:** Telegram servers must not be able to preview, index, or compress the photos. Client-side encryption is mandatory.

## **3\. System Features (Functional Requirements)**

### **3.1 BYOT Onboarding & Handshake**

**Description:** The system must securely authenticate the user's personal Telegram Bot and determine the destination chat ID.

* **FR-1.1:** The app shall provide a UI for the user to input a Telegram Bot API Token.  
* **FR-1.2:** The app shall validate the token by calling the /getMe endpoint.  
* **FR-1.3:** The app shall poll the /getUpdates endpoint to extract the chat\_id when the user sends a setup message to their bot/channel.  
* **FR-1.4:** The app shall generate a secure, random AES-256 key upon successful setup.  
* **FR-1.5:** The token, chat\_id, and AES key shall be stored in the device's Secure Storage (Keychain/Keystore).

### **3.2 Scheduling & App Configuration**

**Description:** User preferences for gym routines, photo frequency, and lock durations.

* **FR-2.1:** The app shall allow the user to configure a **Gym Schedule** (e.g., Mon/Wed/Fri at 5:00 PM).  
* **FR-2.2:** The app shall allow the user to configure a **Progress Photo Schedule** (e.g., Every Sunday at 8:00 AM).  
* **FR-2.3:** The app shall allow the user to configure a **Time-Lock Rule** for captured photos. Options must include:  
  * *Fixed Duration:* Unlock X days after capture (e.g., 30 days).  
  * *Fixed Date:* Unlock on a specific day of the month (e.g., the 1st of every month).  
  * *Milestone:* Unlock after X workouts are logged.

### **3.3 Local Notifications & Reminders**

**Description:** OS-level push notifications to ensure consistency.

* **FR-3.1:** The app shall use local OS alarms (via flutter\_local\_notifications) to schedule reminders.  
* **FR-3.2:** The app shall fire a "Gym Time" notification based on the configured Gym Schedule.  
* **FR-3.3:** The app shall fire a "Photo Time" notification based on the configured Progress Photo Schedule.  
* **FR-3.4:** The app shall fire an "Unlock Alert" notification when a previously locked photo passes its Time-Lock limit and is ready to view.

### **3.4 Offline-First Capture & Encryption**

**Description:** The core loop of taking a photo, preparing it for Telegram, and caching it locally.

* **FR-4.1:** The app shall provide a custom camera interface. (Images must not be saved to the public camera roll).  
* **FR-4.2:** Captured images shall be compressed in-memory to ensure the final file size is safely below 15 MB.  
* **FR-4.3:** The compressed image bytes shall be encrypted in-memory using the stored AES-256 key.  
* **FR-4.4:** The encrypted bytes shall be saved to the local application directory as a generic binary file (e.g., .bin).  
* **FR-4.5:** A database record shall be created in the local DB containing the local file path, the intended unlock\_date (calculated from FR-2.3), and an isUploaded \= false flag.

### **3.5 Background Sync Queue**

**Description:** The system that guarantees data delivery without requiring the user to wait for uploads.

* **FR-5.1:** A background worker shall listen for network connectivity changes.  
* **FR-5.2:** Upon detecting a connection, the worker shall query the local DB for all records where isUploaded \== false.  
* **FR-5.3:** The worker shall upload the local .bin files to Telegram via the sendDocument endpoint.  
* **FR-5.4:** Upon a HTTP 200 OK response, the worker shall parse the returned JSON, extract the file\_id, update the local DB record with the ID, and set isUploaded \= true.  
* **FR-5.5:** The worker *must* delete the local .bin file from the device immediately after a successful sync to free up storage.

### **3.6 Time-Locked Decryption & Visualization**

**Description:** The gallery, unlocking mechanics, and progress tracking visualizations.

* **FR-6.1:** The app shall display a timeline gallery of tracked progress.  
* **FR-6.2:** Items whose unlock\_date is in the future shall be displayed as stylized locked placeholders. The app shall block any attempt to fetch or decrypt these files early.  
* **FR-6.3:** For unlocked items, the app shall call /getFile using the stored file\_id to retrieve a temporary download URL.  
* **FR-6.4:** The app shall download the encrypted .bin file, decrypt it in-memory, and render the resulting bytes to the UI.  
* **FR-6.5 (Visualization):** The app shall provide a **Comparison Mode** allowing the user to select two unlocked photos (e.g., Day 1 vs. Day 30\) and view them side-by-side or with an interactive slider overlay.  
* **FR-6.6 (Visualization):** The app shall provide a **Chronological Slideshow** feature to rapidly flip through all unlocked photos in sequence.

### **3.7 Pinned State Backup & Recovery**

**Description:** The mechanism to prevent data loss if the app is uninstalled.

* **FR-7.1:** After every successful queue sync, the app shall serialize the local database (unlock dates, file\_ids, schedules) into a backup.json file.  
* **FR-7.2:** The backup.json file shall be encrypted and uploaded to Telegram.  
* **FR-7.3:** The app shall call the pinChatMessage API to pin this backup file to the top of the chat, deleting previous backups.  
* **FR-7.4:** On a fresh install, the app shall check for a pinned message, download the backup, decrypt it, and rebuild the local database and notification schedules.

## **4\. Non-Functional Requirements**

### **4.1 Security**

* The Telegram Bot Token and AES encryption key MUST be stored using flutter\_secure\_storage (which utilizes iOS Keychain and Android Keystore).  
* No unencrypted image data shall be written to the device's persistent storage, except temporarily in RAM during capture/decryption.

### **4.2 Performance**

* In-memory encryption/decryption of a 2MB-5MB image must take less than 100ms on modern ARM processors to prevent UI thread blocking.

### **4.3 Reliability**

* The Sync Queue must implement exponential backoff for failed upload attempts.  
* Local notifications must be scheduled using absolute timestamps to ensure they fire even if the device is offline for extended periods.

## **5\. Technology Stack Summary**

* **Frontend:** Flutter / Dart  
* **Local Database:** ObjectBox (preferred for high-performance offline sync) or SQLite / Isar.  
* **Cryptography:** encrypt or cryptography Dart packages (AES-256-GCM).  
* **Background Tasks:** workmanager and connectivity\_plus.  
* **Notifications:** flutter\_local\_notifications.  
* **Cloud Backend:** Telegram Bot API (Direct REST HTTP calls using http or dio).


-- Reference for a fresh business_contacts.db, SQLite version 6.
-- The app creates and migrates its own database in contacts_database.dart.
-- Do not run this on an existing user database.

CREATE TABLE contacts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  scanId INTEGER,
  userId TEXT NOT NULL,
  deviceContactId TEXT NOT NULL DEFAULT '',
  secondaryDeviceContactId TEXT NOT NULL DEFAULT '',
  name TEXT NOT NULL,
  company TEXT NOT NULL DEFAULT '',
  designation TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '',
  alternatePhone TEXT NOT NULL DEFAULT '',
  landline TEXT NOT NULL DEFAULT '',
  secondaryName TEXT NOT NULL DEFAULT '',
  secondaryDesignation TEXT NOT NULL DEFAULT '',
  secondaryPhone TEXT NOT NULL DEFAULT '',
  priorityPerson INTEGER NOT NULL DEFAULT 1,
  email TEXT NOT NULL DEFAULT '',
  website TEXT NOT NULL DEFAULT '',
  address TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'Other',
  notes TEXT NOT NULL DEFAULT '',
  isFavourite INTEGER NOT NULL DEFAULT 0,
  connectionStatus TEXT NOT NULL DEFAULT 'saved',
  createdAt TEXT NOT NULL,
  updatedAt TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS local_profiles (
  userId TEXT PRIMARY KEY NOT NULL,
  phone TEXT NOT NULL DEFAULT '',
  company TEXT NOT NULL DEFAULT '',
  designation TEXT NOT NULL DEFAULT '',
  photo BLOB
);

CREATE TABLE IF NOT EXISTS scan_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  userId TEXT NOT NULL,
  contactId INTEGER,
  name TEXT NOT NULL,
  company TEXT NOT NULL DEFAULT '',
  scannedAt TEXT NOT NULL
);

CREATE TABLE scan_people (
  userId TEXT NOT NULL,
  scanId INTEGER NOT NULL,
  contactId INTEGER NOT NULL,
  PRIMARY KEY(userId, scanId, contactId)
);

CREATE INDEX IF NOT EXISTS scans_by_user ON scan_history(userId, scannedAt, id);

CREATE INDEX IF NOT EXISTS contacts_by_scan ON contacts(userId, scanId);

CREATE INDEX IF NOT EXISTS contacts_user_date ON contacts(userId, createdAt);

PRAGMA user_version = 6;

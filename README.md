# Contractor App

A comprehensive management tool designed for small Indian contractors to streamline project tracking, worker management, and financial operations.

## Features

-   **Project Management**: Create and track multiple projects with detailed financial insights (Money to Give, Money to Get, Total Earnings, Losses).
-   **Worker Management**: maintain worker profiles, changing daily wages, and attendance records.
-   **Daily Work Entry**: Record daily operations including worker attendance and material usage, linked directly to specific projects.
-   **Material Tracking**: Manage material rates with historical lock-in to ensure accurate cost calculations over time.
-   **Financial Dashboard**: Get a global view of your financial health with summaries of total outstanding payments and receivables.
-   **Authentication**: Secure login via Firebase Authentication.

## Tech Stack

-   **Frontend**: Flutter (Dart)
-   **Backend**: Firebase (Firestore, Authentication)
-   **State Management**: `StreamBuilder` / `setState` (Migration to Provider planned)
-   **Internationalization**: `intl` package for date formatting

## Getting Started

### Prerequisites

-   Flutter SDK (>=3.2.0)
-   Firebase Project configured

### Installation

1.  Clone the repository:
    ```bash
    git clone https://github.com/parvezkv/contractor_app.git
    ```
2.  Install dependencies:
    ```bash
    flutter pub get
    ```
3.  Run the app:
    ```bash
    flutter run
    ```

## Security Note

This repository does **not** include the `google-services.json` or `GoogleService-Info.plist` files for security reasons. You must provide your own Firebase configuration files in `android/app/` and `ios/Runner/` respectively to build the app.

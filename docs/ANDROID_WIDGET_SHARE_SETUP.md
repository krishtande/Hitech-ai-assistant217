# HiTech Sovereign Intelligence — Android AppWidget & Share Intent Setup

This document specifies the Android native configuration for homescreen `AppWidgetProvider` and system-wide `ACTION_SEND` Share Intent integration.

---

## 1. Android Manifest Configuration (`AndroidManifest.xml`)

Add the following inside `<application>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<!-- 1. Universal Capture Share Intent -->
<activity
    android:name=".MainActivity"
    android:exported="true"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme">
    
    <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
    </intent-filter>

    <!-- Handle incoming plain text shares -->
    <intent-filter>
        <action android:name="android.intent.action.SEND" />
        <category android:name="android.intent.category.DEFAULT" />
        <data android:mimeType="text/plain" />
    </intent-filter>
    
    <!-- Custom URL Scheme deep links -->
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="hitech" />
    </intent-filter>
</activity>

<!-- 2. Homescreen AppWidget Provider -->
<receiver
    android:name=".HiTechAppWidgetProvider"
    android:exported="true">
    <intent-filter>
        <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
    </intent-filter>
    <meta-data
        android:name="android.appwidget.provider"
        android:resource="@xml/hitech_widget_info" />
</receiver>
```

---

## 2. AppWidget Meta Provider (`android/app/src/main/res/xml/hitech_widget_info.xml`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="250dp"
    android:minHeight="110dp"
    android:updatePeriodMillis="1800000"
    android:previewImage="@drawable/widget_preview"
    android:initialLayout="@layout/hitech_widget_layout"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen">
</appwidget-provider>
```

---

## 3. Widget Layout XML (`android/app/src/main/res/layout/hitech_widget_layout.xml`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="#121212"
    android:orientation="vertical"
    android:padding="14dp">

    <!-- Header -->
    <RelativeLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content">

        <TextView
            android:id="@+id/widget_title"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:text="HITECH"
            android:textColor="#D4AF37"
            android:textStyle="bold"
            android:textSize="12sp" />

        <TextView
            android:id="@+id/widget_vault_status"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:layout_alignParentEnd="true"
            android:text="🔒 Vault Locked"
            android:textColor="#888888"
            android:textSize="10sp" />
    </RelativeLayout>

    <!-- Top Focus -->
    <TextView
        android:id="@+id/widget_task_label"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:text="STRATEGIC FOCUS"
        android:textColor="#777777"
        android:textSize="9sp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/widget_top_task"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="Review Q3 Strategic Liquidity Memo"
        android:textColor="#FFFFFF"
        android:textSize="13sp"
        android:maxLines="1"
        android:ellipsize="end" />

    <!-- Actions -->
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="10dp"
        android:orientation="horizontal">

        <Button
            android:id="@+id/btn_quick_ask"
            android:layout_width="0dp"
            android:layout_height="34dp"
            android:layout_weight="1"
            android:backgroundTint="#26D4AF37"
            android:text="⚡ Quick Ask"
            android:textColor="#D4AF37"
            android:textSize="11sp" />

        <Space
            android:layout_width="8dp"
            android:layout_height="wrap_content" />

        <Button
            android:id="@+id/btn_voice"
            android:layout_width="0dp"
            android:layout_height="34dp"
            android:layout_weight="1"
            android:backgroundTint="#22FFFFFF"
            android:text="🎙️ Voice"
            android:textColor="#FFFFFF"
            android:textSize="11sp" />
    </LinearLayout>
</LinearLayout>
```

---

## 4. Kotlin AppWidgetProvider (`HiTechAppWidgetProvider.kt`)

```kotlin
package com.example.hitech

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

class HiTechAppWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val topTask = prefs.getString("flutter.widget_top_task", "Review Q3 Strategic Liquidity Memo")
        val isVaultLocked = prefs.getBoolean("flutter.widget_vault_locked", true)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.hitech_widget_layout)
            views.setTextViewText(R.id.widget_top_task, topTask)
            views.setTextViewText(
                R.id.widget_vault_status,
                if (isVaultLocked) "🔒 Vault Locked" else "🔓 Vault Open"
            )

            // Deep link: Quick Ask
            val quickAskIntent = Intent(Intent.ACTION_VIEW, Uri.parse("hitech://quick_ask"))
            val quickAskPending = PendingIntent.getActivity(
                context, 0, quickAskIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.btn_quick_ask, quickAskPending)

            // Deep link: Voice
            val voiceIntent = Intent(Intent.ACTION_VIEW, Uri.parse("hitech://voice"))
            val voicePending = PendingIntent.getActivity(
                context, 1, voiceIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.btn_voice, voicePending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
```

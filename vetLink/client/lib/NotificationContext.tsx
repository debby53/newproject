import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { notificationAPI } from './apiService';
import { useAuth } from './AuthContext';

export interface Notification {
  id?: number;
  userId: number;
  title: string;
  message: string;
  type: 'ALERT' | 'INFO' | 'SUCCESS' | 'WARNING';
  isRead?: boolean;
  relatedCaseId?: number;
  createdAt?: string;
}

interface NotificationContextType {
  notifications: Notification[];
  unreadCount: number;
  isLoading: boolean;
  fetchNotifications: () => Promise<void>;
  fetchUnreadCount: () => Promise<void>;
  markAsRead: (id: number) => Promise<void>;
  markAllAsRead: () => Promise<void>;
  deleteNotification: (id: number) => Promise<void>;
  deleteAllNotifications: () => Promise<void>;
  addNotification: (notification: Notification) => void;
  clearNotifications: () => void;
}

const NotificationContext = createContext<NotificationContextType | undefined>(undefined);

function normalizeNotifications(data: Notification[] | null | undefined): Notification[] {
  return (data || []).map((n) => ({
    ...n,
    type: (n.type || 'INFO') as Notification['type'],
  }));
}

function countUnread(notifications: Notification[]): number {
  return notifications.filter((n) => !n.isRead).length;
}

export function NotificationProvider({ children }: { children: React.ReactNode }) {
  const { user, isLoading: authLoading } = useAuth();
  const [notifications, setNotifications] = useState<Notification[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);
  const [isLoading, setIsLoading] = useState(false);

  const userId = user?.id ? Number(user.id) : null;

  const fetchNotifications = useCallback(async () => {
    if (!userId) return;

    setIsLoading(true);
    try {
      const data = await notificationAPI.getNotificationsByUserId(userId);
      const typedNotifications = normalizeNotifications(data);
      setNotifications(typedNotifications);
      setUnreadCount(countUnread(typedNotifications));
    } catch (error) {
      console.error('Failed to fetch notifications:', error);
    } finally {
      setIsLoading(false);
    }
  }, [userId]);

  const fetchUnreadCount = useCallback(async () => {
    if (!userId) return;

    try {
      const data = await notificationAPI.getUnreadCount(userId);
      setUnreadCount(data?.unreadCount || 0);
    } catch (error) {
      console.error('Failed to fetch unread count:', error);
    }
  }, [userId]);

  const refreshNotifications = useCallback(async () => {
    await fetchNotifications();
  }, [fetchNotifications]);

  useEffect(() => {
    if (authLoading || !userId) {
      if (!userId) {
        setNotifications([]);
        setUnreadCount(0);
      }
      return;
    }

    refreshNotifications();

    const interval = setInterval(() => {
      refreshNotifications();
    }, 30000);

    return () => clearInterval(interval);
  }, [authLoading, userId, refreshNotifications]);

  const markAsRead = useCallback(async (id: number) => {
    try {
      await notificationAPI.markNotificationAsRead(id);
      setNotifications((prev) => {
        const updated = prev.map((n) => (n.id === id ? { ...n, isRead: true } : n));
        setUnreadCount(countUnread(updated));
        return updated;
      });
    } catch (error) {
      console.error('Failed to mark notification as read:', error);
    }
  }, []);

  const markAllAsRead = useCallback(async () => {
    if (!userId) return;

    try {
      await notificationAPI.markAllAsRead(userId);
      setNotifications((prev) => prev.map((n) => ({ ...n, isRead: true })));
      setUnreadCount(0);
    } catch (error) {
      console.error('Failed to mark all as read:', error);
    }
  }, [userId]);

  const deleteNotification = useCallback(async (id: number) => {
    try {
      await notificationAPI.deleteNotification(id);
      setNotifications((prev) => {
        const updated = prev.filter((n) => n.id !== id);
        setUnreadCount(countUnread(updated));
        return updated;
      });
    } catch (error) {
      console.error('Failed to delete notification:', error);
    }
  }, []);

  const deleteAllNotifications = useCallback(async () => {
    if (!userId) return;

    try {
      await notificationAPI.deleteAllNotifications(userId);
      setNotifications([]);
      setUnreadCount(0);
    } catch (error) {
      console.error('Failed to delete all notifications:', error);
    }
  }, [userId]);

  const addNotification = useCallback((notification: Notification) => {
    setNotifications((prev) => {
      const updated = [notification, ...prev];
      setUnreadCount(countUnread(updated));
      return updated;
    });
  }, []);

  const clearNotifications = useCallback(() => {
    setNotifications([]);
    setUnreadCount(0);
  }, []);

  return (
    <NotificationContext.Provider
      value={{
        notifications,
        unreadCount,
        isLoading,
        fetchNotifications,
        fetchUnreadCount,
        markAsRead,
        markAllAsRead,
        deleteNotification,
        deleteAllNotifications,
        addNotification,
        clearNotifications,
      }}
    >
      {children}
    </NotificationContext.Provider>
  );
}

export function useNotifications() {
  const context = useContext(NotificationContext);
  if (!context) {
    throw new Error('useNotifications must be used within NotificationProvider');
  }
  return context;
}

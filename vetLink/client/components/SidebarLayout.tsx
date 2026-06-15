import Header from './Header';
import Sidebar from './Sidebar';
import { useAuth } from '@/lib/AuthContext';
import { Navigate } from 'react-router-dom';
import { ReactNode } from 'react';

import { RingtoneManager } from '@/lib/RingtoneManager';
import { useEffect } from 'react';

interface SidebarLayoutProps {
  children: ReactNode;
}

export default function SidebarLayout({ children }: SidebarLayoutProps) {
  const { user, isAuthenticated, isLoading } = useAuth();

  // Unlock audio context on first user interaction
  useEffect(() => {
    const unlockAudio = () => {
      RingtoneManager.unlockAudio();
      // Remove listeners after first successful unlock attempt
      window.removeEventListener('click', unlockAudio);
      window.removeEventListener('keydown', unlockAudio);
      window.removeEventListener('touchstart', unlockAudio);
    };

    window.addEventListener('click', unlockAudio);
    window.addEventListener('keydown', unlockAudio);
    window.addEventListener('touchstart', unlockAudio);

    return () => {
      window.removeEventListener('click', unlockAudio);
      window.removeEventListener('keydown', unlockAudio);
      window.removeEventListener('touchstart', unlockAudio);
    };
  }, []);

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-screen bg-gradient-to-br from-primary/5 via-white to-secondary/5">
        <div className="text-center">
          <div className="inline-flex items-center justify-center h-12 w-12 rounded-lg bg-primary/10 mb-4">
            <div className="h-8 w-8 border-4 border-primary border-r-transparent rounded-full animate-spin"></div>
          </div>
          <p className="text-muted-foreground">Loading...</p>
        </div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return <Navigate to="/login" replace />;
  }

  // Redirect PENDING_VERIFICATION users to dashboard which handles the pending view
  // or show a restricted view. Here we redirect to /dashboard which shows PendingVerificationDashboard
  if (user?.status !== 'ACTIVE' && user?.role !== 'admin') {
    return <Navigate to="/dashboard" replace />;
  }

  return (
    <>
      <Header />
      <div className="flex h-screen overflow-hidden bg-gray-50 pt-16">
        <Sidebar />
        <main className="flex-1 overflow-y-auto lg:ml-64 pb-20 lg:pb-0">
          {children}
        </main>
      </div>
    </>
  );
}

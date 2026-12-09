import './globals.css';
import type { Metadata } from 'next';
export const metadata: Metadata = { title: 'Nigeria Info | Live Debate Polls', description: 'Live audience polling for the Nigeria Info Presidential Candidates’ Surrogates Debate.' };
export default function RootLayout({ children }: { children: React.ReactNode }) { return <html lang="en"><body>{children}</body></html>; }

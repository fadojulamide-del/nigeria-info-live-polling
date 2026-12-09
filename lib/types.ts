export type Poll = {
  id: string;
  title: string;
  question: string;
  category: string;
  poll_type: 'single_choice' | 'rating' | 'word_cloud';
  options: string[];
  status: 'draft' | 'open' | 'closed';
  results_published: boolean;
  created_at: string;
};

export type PollResult = { option: string; votes: number; percentage: number };

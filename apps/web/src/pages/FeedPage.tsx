import React, { useState } from 'react';
import { Disc3, Dumbbell, Hand, MessageSquare, Send } from 'lucide-react';
import { FeedPost } from '../types/clockd';
import { formatCompactDuration } from '../utils/format';

interface FeedPageProps {
  posts: FeedPost[];
  onToggleRespect: (postId: string) => void;
  onAddComment: (postId: string, text: string) => void;
}

export const FeedPage: React.FC<FeedPageProps> = ({
  posts,
  onToggleRespect,
  onAddComment,
}) => {
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  const [openCommentsFor, setOpenCommentsFor] = useState<Record<string, boolean>>({});

  const handleSubmitComment = (e: React.FormEvent, postId: string) => {
    e.preventDefault();
    const text = (drafts[postId] ?? '').trim();
    if (!text) return;
    onAddComment(postId, text);
    setDrafts((prev) => ({ ...prev, [postId]: '' }));
    setOpenCommentsFor((prev) => ({ ...prev, [postId]: true }));
  };

  return (
    <div className="flex-1 min-h-0 overflow-y-auto no-scrollbar px-4 py-3.5 flex flex-col gap-4">
      {/* Editorial Header */}
      <div>
        <p className="text-[10px] font-mono-tabular uppercase tracking-[0.18em] text-[#9CA3AF]">
          ACCOUNTABILITY FEED
        </p>
        <h1 className="font-serif-editorial text-[28px] leading-tight text-[#F5F5F5] mt-0.5">
          Watch friends <span className="italic text-[#F2C94C]">put in the work.</span>
        </h1>
      </div>

      {/* Feed Cards */}
      <div className="flex flex-col gap-4 pb-3">
        {posts.map((post) => {
          const isCommentOpen = openCommentsFor[post.id] ?? true;

          return (
            <article
              key={post.id}
              className="rounded-3xl bg-[#151517] border border-white/[0.08] overflow-hidden flex flex-col"
            >
              {/* Author Top Row */}
              <div className="px-3.5 py-3 flex items-center justify-between">
                <div className="flex items-center gap-2.5 min-w-0">
                  <div
                    className={`w-8 h-8 rounded-full flex items-center justify-center text-[11px] font-semibold shrink-0 border ${
                      post.isMe
                        ? 'bg-[#F2C94C]/18 border-[#F2C94C]/45 text-[#F2C94C]'
                        : 'bg-[#0B0B0C] border-white/10 text-[#F5F5F5]'
                    }`}
                  >
                    {post.initials}
                  </div>
                  <div className="min-w-0">
                    <div className="flex items-center gap-1.5">
                      <span className="text-xs font-semibold text-[#F5F5F5] truncate">
                        {post.authorName}
                      </span>
                      <span className="text-[10px] font-mono-tabular text-[#F2C94C]">
                        DAY {post.streakDay}
                      </span>
                    </div>
                    <p className="text-[10px] text-[#9CA3AF] truncate">
                      {post.gymName} • {post.dateLabel}
                    </p>
                  </div>
                </div>

                <span className="text-[10px] font-mono-tabular text-zinc-500 shrink-0">
                  {post.authorHandle}
                </span>
              </div>

              {/* BeReal-style Photo with Overlaid Duration & Floating Comment Bubbles */}
              <div className="relative aspect-[4/4.2] bg-[#0B0B0C] overflow-hidden">
                <img
                  src={post.photoDataUrl}
                  alt={`${post.authorName} gym session`}
                  className="w-full h-full object-cover"
                />
                <div
                  aria-hidden="true"
                  className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/35 via-transparent to-black/85"
                />

                {/* Floating Stacked Frosted Comment Bubbles (Latent style) */}
                {post.comments.length > 0 && (
                  <div className="absolute top-3 inset-x-3 flex flex-col gap-1.5 z-10">
                    {post.comments.slice(-2).map((c) => (
                      <div
                        key={c.id}
                        className="self-start max-w-[92%] rounded-2xl bg-black/68 backdrop-blur-md border border-white/12 px-3 py-2 flex items-center gap-2 shadow-lg"
                      >
                        <div className="w-5 h-5 rounded-full bg-[#F2C94C]/20 border border-[#F2C94C]/40 flex items-center justify-center text-[9px] font-semibold text-[#F2C94C] shrink-0">
                          {c.authorHandle.replace('@', '').slice(0, 1).toUpperCase()}
                        </div>
                        <div className="min-w-0">
                          <span className="text-[10px] font-mono-tabular text-[#9CA3AF] mr-1.5">
                            {c.authorHandle}
                          </span>
                          <span className="text-[11px] text-[#F5F5F5]">{c.text}</span>
                        </div>
                      </div>
                    ))}
                  </div>
                )}

                {/* Bottom-Left Duration & Time Range Overlay */}
                <div className="absolute bottom-3 left-3.5 right-3.5 flex items-end justify-between z-10">
                  <div>
                    <p className="font-serif-editorial text-4xl leading-none text-[#F5F5F5] tabular-nums drop-shadow">
                      {formatCompactDuration(post.durationSec)}
                    </p>
                    <p className="text-[10px] font-mono-tabular text-zinc-300 mt-1">
                      {post.timeRangeLabel}
                    </p>
                  </div>
                  <span className="px-2.5 py-1 rounded-full bg-black/65 backdrop-blur-md border border-white/10 text-[10px] font-mono-tabular text-[#F2C94C]">
                    PROOF VERIFIED
                  </span>
                </div>
              </div>

              {/* Lift, Song, Respect & Comment Bar */}
              <div className="p-3.5 flex flex-col gap-2.5">
                <div className="rounded-xl bg-[#0B0B0C] border border-white/[0.06] px-3 py-2 flex flex-col gap-1">
                  <div className="flex items-center gap-2 text-xs text-[#F5F5F5]">
                    <Dumbbell className="w-3.5 h-3.5 text-[#F2C94C] shrink-0" />
                    <span className="truncate font-medium">{post.bestLiftLabel}</span>
                  </div>
                  <div className="flex items-center gap-2 text-[11px] text-[#9CA3AF]">
                    <Disc3 className="w-3.5 h-3.5 text-zinc-500 shrink-0" />
                    <span className="truncate">{post.topSongLabel}</span>
                  </div>
                </div>

                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => onToggleRespect(post.id)}
                      className={`h-8 px-3 rounded-full text-[11px] font-medium flex items-center gap-1.5 border transition-all active:scale-95 cursor-pointer ${
                        post.respectedByMe
                          ? 'bg-[#F2C94C]/15 border-[#F2C94C]/45 text-[#F2C94C]'
                          : 'bg-[#0B0B0C] border-white/[0.08] hover:border-white/25 text-zinc-300'
                      }`}
                    >
                      <Hand className="w-3.5 h-3.5" />
                      <span>Respect</span>
                      <span className="font-mono-tabular text-[10px] opacity-85">
                        {post.respectCount}
                      </span>
                    </button>

                    <button
                      type="button"
                      onClick={() =>
                        setOpenCommentsFor((prev) => ({
                          ...prev,
                          [post.id]: !isCommentOpen,
                        }))
                      }
                      className="h-8 px-2.5 rounded-full bg-[#0B0B0C] border border-white/[0.08] hover:border-white/25 text-[11px] text-[#9CA3AF] flex items-center gap-1.5 cursor-pointer"
                    >
                      <MessageSquare className="w-3 h-3" />
                      <span className="font-mono-tabular">{post.comments.length}</span>
                    </button>
                  </div>

                  <span className="text-[11px] text-zinc-500 italic truncate">
                    “{post.mantra}”
                  </span>
                </div>

                {/* Quick Comment Input */}
                {isCommentOpen && (
                  <form
                    onSubmit={(e) => handleSubmitComment(e, post.id)}
                    className="flex items-center gap-1.5 pt-0.5"
                  >
                    <input
                      type="text"
                      value={drafts[post.id] ?? ''}
                      onChange={(e) =>
                        setDrafts((prev) => ({ ...prev, [post.id]: e.target.value }))
                      }
                      placeholder="Drop hype or comment…"
                      className="flex-1 h-8 px-3 rounded-full bg-[#0B0B0C] border border-white/[0.08] focus:border-[#F2C94C]/45 focus:outline-none text-xs text-[#F5F5F5] placeholder:text-zinc-600"
                    />
                    <button
                      type="submit"
                      aria-label="Post comment"
                      className="w-8 h-8 rounded-full bg-[#F2C94C] hover:bg-[#E5B83B] text-[#0B0B0C] flex items-center justify-center shrink-0 cursor-pointer transition-colors"
                    >
                      <Send className="w-3.5 h-3.5" />
                    </button>
                  </form>
                )}
              </div>
            </article>
          );
        })}
      </div>
    </div>
  );
};

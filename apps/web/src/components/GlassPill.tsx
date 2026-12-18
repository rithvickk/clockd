import React from 'react';

interface GlassPillProps {
  icon: React.ReactNode;
  title: string;
  subtitle?: string;
  onClick?: () => void;
  className?: string;
}

export const GlassPill: React.FC<GlassPillProps> = ({
  icon,
  title,
  subtitle,
  onClick,
  className = '',
}) => {
  const baseClass = `bg-black/68 backdrop-blur-md border border-white/10 rounded-2xl px-2.5 py-2 flex items-center gap-2.5 shadow-[0_8px_24px_rgba(0,0,0,0.45)] ${className}`;

  const content = (
    <>
      <div className="w-7 h-7 rounded-xl bg-[#F2C94C] text-[#0B0B0C] flex items-center justify-center shrink-0 shadow-[0_0_12px_rgba(242,201,76,0.3)]">
        {icon}
      </div>
      <div className="min-w-0 text-left">
        <p className="text-[11px] font-semibold text-[#F5F5F5] leading-tight truncate">
          {title}
        </p>
        {subtitle && (
          <p className="text-[10px] text-[#9CA3AF] leading-tight truncate mt-0.5">
            {subtitle}
          </p>
        )}
      </div>
    </>
  );

  if (onClick) {
    return (
      <button
        type="button"
        onClick={onClick}
        className={`${baseClass} hover:border-[#F2C94C]/40 transition-colors cursor-pointer`}
      >
        {content}
      </button>
    );
  }

  return <div className={baseClass}>{content}</div>;
};

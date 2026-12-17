export const DIRECT_S3_UPLOAD_ENABLED = process.env.NEXT_PUBLIC_DIRECT_S3_UPLOAD === "true";
export const MAX_DIRECT_UPLOAD_BYTES = 10 * 1024 * 1024;
export const MAX_LOCAL_UPLOAD_BYTES = 50 * 1024 * 1024;

export const DIRECT_UPLOAD_ACCEPT = ".csv,.docx,.jpeg,.jpg,.pdf,.png,.txt,.webp,.xlsx";

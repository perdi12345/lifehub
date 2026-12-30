export const DIRECT_S3_UPLOAD_ENABLED = process.env.NEXT_PUBLIC_DIRECT_S3_UPLOAD === "true";
export const MAX_USER_FILE_BYTES = 1024 * 1024 * 1024;
export const MAX_FILE_UPLOAD_BYTES = MAX_USER_FILE_BYTES;

export const DIRECT_UPLOAD_ACCEPT = ".csv,.docx,.jpeg,.jpg,.pdf,.png,.svg,.txt,.webp,.xlsx";

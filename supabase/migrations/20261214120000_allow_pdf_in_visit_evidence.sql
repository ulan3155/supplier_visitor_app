-- Allow PDF documents (e.g. Surat Tugas / Undangan) in visit-evidence private bucket
-- and raise file_size_limit from 5 MB to 10 MB.
update storage.buckets
set
  file_size_limit = 10485760,
  allowed_mime_types = array[
    'image/jpeg',
    'image/png',
    'image/webp',
    'application/pdf'
  ]
where id = 'visit-evidence';

# Privacy

Video files, extracted audio, transcripts, translations, and generated outputs are processed by the configured backend and AI providers. Configure provider accounts and review their retention terms before enabling real processing. Files are stored under `STORAGE_DIR`; this starter currently requires operators to remove expired jobs themselves. Do not deploy without HTTPS, strong authentication, storage lifecycle cleanup, and a retention policy. Users can request deletion by job identifier through the operator until the deletion endpoint is implemented.

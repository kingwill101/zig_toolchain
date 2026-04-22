#ifndef TEXT_METRICS_H
#define TEXT_METRICS_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef enum text_line_ending {
    TEXT_LINE_ENDING_NONE = 0,
    TEXT_LINE_ENDING_LF = 1,
    TEXT_LINE_ENDING_CRLF = 2,
    TEXT_LINE_ENDING_CR = 3,
    TEXT_LINE_ENDING_MIXED = 4,
} text_line_ending;

typedef struct text_scan_options {
    bool treat_underscore_as_word;
    bool treat_hyphen_as_word;
} text_scan_options;

typedef struct text_scan_result {
    uint64_t byte_length;
    uint64_t line_count;
    uint64_t word_count;
    uint64_t whitespace_count;
    uint64_t digit_count;
    uint64_t longest_line_bytes;
    int64_t first_non_ascii_offset;
    text_line_ending line_ending;
    bool ascii_only;
    bool ends_with_newline;
    bool has_trailing_whitespace;
} text_scan_result;

void text_scan_buffer(
    const uint8_t *data,
    size_t len,
    const text_scan_options *options,
    text_scan_result *out_result
);

int64_t text_find_substring(
    const uint8_t *haystack,
    size_t haystack_len,
    const uint8_t *needle,
    size_t needle_len,
    bool case_sensitive
);

#ifdef __cplusplus
}
#endif

#endif

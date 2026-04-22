#include "text_metrics.h"

#include <ctype.h>
#include <string.h>

static int is_word_byte(unsigned char ch, const text_scan_options *options) {
    if (isalnum((int) ch)) {
        return 1;
    }
    if (options->treat_underscore_as_word && ch == '_') {
        return 1;
    }
    if (options->treat_hyphen_as_word && ch == '-') {
        return 1;
    }
    return 0;
}

static text_line_ending detect_line_ending(int saw_lf, int saw_crlf, int saw_cr) {
    const int flavors = (saw_lf != 0) + (saw_crlf != 0) + (saw_cr != 0);

    if (flavors == 0) {
        return TEXT_LINE_ENDING_NONE;
    }
    if (flavors > 1) {
        return TEXT_LINE_ENDING_MIXED;
    }
    if (saw_crlf) {
        return TEXT_LINE_ENDING_CRLF;
    }
    if (saw_cr) {
        return TEXT_LINE_ENDING_CR;
    }
    return TEXT_LINE_ENDING_LF;
}

void text_scan_buffer(
    const uint8_t *data,
    size_t len,
    const text_scan_options *options,
    text_scan_result *out_result
) {
    text_scan_result result = {0};
    text_scan_options default_options = {false, false};
    const text_scan_options *active_options = options != NULL ? options : &default_options;
    size_t current_line_bytes = 0;
    size_t index = 0;
    int in_word = 0;
    int saw_lf = 0;
    int saw_crlf = 0;
    int saw_cr = 0;

    if (out_result == NULL) {
        return;
    }

    result.byte_length = (uint64_t) len;
    result.first_non_ascii_offset = -1;
    result.ascii_only = true;

    if (len > 0) {
        result.line_count = 1;
    }

    while (index < len) {
        unsigned char ch = data[index];

        if (ch > 0x7fU && result.first_non_ascii_offset < 0) {
            result.first_non_ascii_offset = (int64_t) index;
            result.ascii_only = false;
        }

        if (isspace((int) ch)) {
            result.whitespace_count++;
        }
        if (isdigit((int) ch)) {
            result.digit_count++;
        }

        if (ch == '\r') {
            if (current_line_bytes > result.longest_line_bytes) {
                result.longest_line_bytes = current_line_bytes;
            }
            current_line_bytes = 0;
            in_word = 0;

            if ((index + 1) < len && data[index + 1] == '\n') {
                saw_crlf = 1;
                index += 2;
            } else {
                saw_cr = 1;
                index += 1;
            }

            result.line_count++;
            continue;
        }

        if (ch == '\n') {
            if (current_line_bytes > result.longest_line_bytes) {
                result.longest_line_bytes = current_line_bytes;
            }
            current_line_bytes = 0;
            in_word = 0;
            saw_lf = 1;
            index += 1;
            result.line_count++;
            continue;
        }

        current_line_bytes++;

        if (is_word_byte(ch, active_options)) {
            if (!in_word) {
                result.word_count++;
            }
            in_word = 1;
        } else {
            in_word = 0;
        }

        index += 1;
    }

    if (current_line_bytes > result.longest_line_bytes) {
        result.longest_line_bytes = current_line_bytes;
    }

    result.line_ending = detect_line_ending(saw_lf, saw_crlf, saw_cr);
    result.ends_with_newline = len > 0 && (data[len - 1] == '\n' || data[len - 1] == '\r');

    if (len > 0) {
        size_t trimmed_end = len;
        while (trimmed_end > 0 && (data[trimmed_end - 1] == '\n' || data[trimmed_end - 1] == '\r')) {
            trimmed_end--;
        }
        if (trimmed_end > 0) {
            unsigned char tail = data[trimmed_end - 1];
            result.has_trailing_whitespace = isspace((int) tail) && tail != '\n' && tail != '\r';
        }
    }

    *out_result = result;
}

static int equals_ignore_ascii_case(
    const uint8_t *left,
    const uint8_t *right,
    size_t len
) {
    size_t index;

    for (index = 0; index < len; index++) {
        unsigned char left_ch = left[index];
        unsigned char right_ch = right[index];
        if (tolower((int) left_ch) != tolower((int) right_ch)) {
            return 0;
        }
    }

    return 1;
}

int64_t text_find_substring(
    const uint8_t *haystack,
    size_t haystack_len,
    const uint8_t *needle,
    size_t needle_len,
    bool case_sensitive
) {
    size_t index;

    if (needle_len == 0) {
        return 0;
    }
    if (haystack_len < needle_len) {
        return -1;
    }

    for (index = 0; index <= haystack_len - needle_len; index++) {
        if (case_sensitive) {
            if (memcmp(haystack + index, needle, needle_len) == 0) {
                return (int64_t) index;
            }
        } else if (equals_ignore_ascii_case(haystack + index, needle, needle_len)) {
            return (int64_t) index;
        }
    }

    return -1;
}

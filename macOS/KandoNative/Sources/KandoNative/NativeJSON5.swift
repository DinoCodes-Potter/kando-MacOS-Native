import Foundation

/// Minimal JSON5-to-JSON normalizer for Kando's theme descriptors.
/// Supports line/block comments, single-quoted strings, unquoted object keys and trailing commas.
enum NativeJSON5 {
    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let source = String(decoding: data, as: UTF8.self)
        let normalized = try normalize(source)
        return try JSONDecoder().decode(type, from: Data(normalized.utf8))
    }

    static func normalize(_ source: String) throws -> String {
        let characters = Array(source)
        var output = ""
        var index = 0

        func isIdentifierStart(_ character: Character) -> Bool {
            character.isLetter || character == "_" || character == "$"
        }

        func isIdentifierPart(_ character: Character) -> Bool {
            character.isLetter || character.isNumber || character == "_" || character == "$"
        }

        func nextNonWhitespace(after start: Int) -> Int {
            var cursor = start
            while cursor < characters.count && characters[cursor].isWhitespace {
                cursor += 1
            }
            return cursor
        }

        while index < characters.count {
            let character = characters[index]

            if character == "/", index + 1 < characters.count {
                let next = characters[index + 1]
                if next == "/" {
                    index += 2
                    while index < characters.count && characters[index] != "\n" {
                        index += 1
                    }
                    continue
                }
                if next == "*" {
                    index += 2
                    var closed = false
                    while index + 1 < characters.count {
                        if characters[index] == "*", characters[index + 1] == "/" {
                            index += 2
                            closed = true
                            break
                        }
                        index += 1
                    }
                    if !closed {
                        throw NativeJSON5Error.unterminatedComment
                    }
                    continue
                }
            }

            if character == "'" || character == "\"" {
                let quote = character
                output.append("\"")
                index += 1
                var closed = false

                while index < characters.count {
                    let value = characters[index]
                    if value == "\\" {
                        guard index + 1 < characters.count else {
                            throw NativeJSON5Error.unterminatedString
                        }
                        let escaped = characters[index + 1]
                        if quote == "'", escaped == "'" {
                            output.append("'")
                        } else if quote == "'", escaped == "\"" {
                            output.append("\\\"")
                        } else {
                            output.append("\\")
                            output.append(escaped)
                        }
                        index += 2
                        continue
                    }
                    if value == quote {
                        output.append("\"")
                        index += 1
                        closed = true
                        break
                    }
                    if quote == "'", value == "\"" {
                        output.append("\\\"")
                    } else {
                        output.append(value)
                    }
                    index += 1
                }

                if !closed {
                    throw NativeJSON5Error.unterminatedString
                }
                continue
            }

            if isIdentifierStart(character) {
                let start = index
                index += 1
                while index < characters.count && isIdentifierPart(characters[index]) {
                    index += 1
                }
                let identifier = String(characters[start..<index])
                let lookahead = nextNonWhitespace(after: index)
                if lookahead < characters.count && characters[lookahead] == ":" {
                    output.append("\"")
                    output.append(identifier)
                    output.append("\"")
                } else {
                    output.append(identifier)
                }
                continue
            }

            if character == "," {
                let lookahead = nextNonWhitespace(after: index + 1)
                if lookahead < characters.count &&
                    (characters[lookahead] == "}" || characters[lookahead] == "]") {
                    index += 1
                    continue
                }
            }

            output.append(character)
            index += 1
        }

        return output
    }
}

enum NativeJSON5Error: LocalizedError {
    case unterminatedComment
    case unterminatedString

    var errorDescription: String? {
        switch self {
        case .unterminatedComment: return "The JSON5 descriptor contains an unterminated block comment."
        case .unterminatedString: return "The JSON5 descriptor contains an unterminated string."
        }
    }
}

package com.saudux.waqar.core

/**
 * D281: which form of a word stands after a number, by each language's own rule (Unicode CLDR). Arabic has its own
 * agreement in [Arabic]. The word itself is the singular's key for [ONE] and the plural's for [MANY]; a language with a
 * form between them, as Russian, has it under «آيات|few».
 */
enum class Plural {
    ONE, FEW, MANY;

    companion object {
        fun of(value: Int, language: String): Plural {
            val n = kotlin.math.abs(value)
            return when (language) {
                "ru" -> when {
                    n % 10 == 1 && n % 100 != 11 -> ONE
                    n % 10 in 2..4 && n % 100 !in 12..14 -> FEW
                    else -> MANY
                }
                // Nothing is singular too: «0 minute».
                "fr", "hi", "bn", "fa" -> if (n <= 1) ONE else MANY
                else -> if (n == 1) ONE else MANY
            }
        }

        /** [singular] or [plural] in the language on screen, as it is said after [value]. */
        fun word(value: Int, singular: String, plural: String): String = when (of(value, Words.language.code)) {
            ONE -> tr(singular)
            FEW -> Words.optional("$plural|few") ?: tr(plural)
            MANY -> tr(plural)
        }
    }
}

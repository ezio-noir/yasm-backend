package dev.ezionoir.yasm.user.validation;

import jakarta.validation.ConstraintValidatorContext;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.Mockito;

import static org.assertj.core.api.Assertions.assertThat;

public class UsernameValidationTests {
    private final UsernameValidator validator = new UsernameValidator();
    private final ConstraintValidatorContext context = Mockito.mock(
        ConstraintValidatorContext.class,
        Mockito.RETURNS_DEEP_STUBS
    );

    @ParameterizedTest
    @ValueSource(strings = {"abc", "ak1", "Ab_FF", "a_b_cdefghIJKLMNOPq_"})
    void givenValidUsername_shouldAccept(String username) {
        assertThat(validator.isValid(username, context)).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"ab", "00", "a"})
    void givenShortUsername_shouldReject(String username) {
        assertThat(validator.isValid(username, context)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {"abcdefghijklmnopqrstu"})
    void givenLongUsername_shouldReject(String username) {
        assertThat(validator.isValid(username, context)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {"a.b.c", "Ábd_efg"})
    void givenInvalidCharacters_shouldReject(String username) {
        assertThat(validator.isValid(username, context)).isFalse();
    }
}

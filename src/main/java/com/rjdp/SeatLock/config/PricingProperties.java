package com.rjdp.SeatLock.config;

import jakarta.validation.constraints.NotNull;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

import java.math.BigDecimal;

@Validated
@ConfigurationProperties(prefix = "pricing")
public record PricingProperties(
        @NotNull BigDecimal feeRate
) {}

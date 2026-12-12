package com.rjdp.seatlock.common.config;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

import java.math.BigDecimal;

@Validated
@ConfigurationProperties(prefix = "pricing")
public record PricingProperties(
        @NotNull @DecimalMin("0.0") @DecimalMax("1.0") BigDecimal feeRate
) {}

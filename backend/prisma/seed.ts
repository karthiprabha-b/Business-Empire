import { PrismaClient } from '@prisma/client';
import bcrypt from 'bcryptjs';
import {
  BOARD_LAYOUT_48,
  CITIES_CATALOG,
  CURRENCY_RATES_SEED,
  ECONOMIC_EVENTS_SEED,
  INFRASTRUCTURE_CATALOG,
  STOCK_COMPANIES_SEED,
} from '../src/config/catalog';
import { env } from '../src/config/env';

const prisma = new PrismaClient();

export async function runSeed() {
  console.log('Seeding Business Empire database...');

  // 1. Seed Cities
  const citySlugToId = new Map<string, string>();
  for (const city of CITIES_CATALOG) {
    const upserted = await prisma.city.upsert({
      where: { slug: city.slug },
      update: {
        name: city.name,
        country: city.country,
        continent: city.continent,
        regionGroup: city.regionGroup,
        imageKey: city.imageKey,
        colorHex: city.colorHex,
        priceTier: city.priceTier,
        purchasePrice: city.purchasePrice,
        baseRent: city.baseRent,
        baseDevelopmentRevenue: city.baseDevelopmentRevenue,
        developmentCost: city.developmentCost,
        economicDemand: city.economicDemand,
        riskScore: city.riskScore,
        marketValuation: city.marketValuation,
        landmarkDescription: city.landmarkDescription,
      },
      create: {
        slug: city.slug,
        name: city.name,
        country: city.country,
        continent: city.continent,
        regionGroup: city.regionGroup,
        imageKey: city.imageKey,
        colorHex: city.colorHex,
        priceTier: city.priceTier,
        purchasePrice: city.purchasePrice,
        baseRent: city.baseRent,
        baseDevelopmentRevenue: city.baseDevelopmentRevenue,
        developmentCost: city.developmentCost,
        economicDemand: city.economicDemand,
        riskScore: city.riskScore,
        marketValuation: city.marketValuation,
        landmarkDescription: city.landmarkDescription,
      },
    });
    citySlugToId.set(city.slug, upserted.id);
  }

  // 2. Seed 48 Board Tiles
  for (const tile of BOARD_LAYOUT_48) {
    const cityId = tile.citySlug ? citySlugToId.get(tile.citySlug) ?? null : null;
    await prisma.boardTile.upsert({
      where: { tileIndex: tile.tileIndex },
      update: {
        side: tile.side,
        positionOnSide: tile.positionOnSide,
        isCorner: tile.isCorner,
        tileType: tile.tileType,
        label: tile.label,
        subtitle: tile.subtitle,
        colorHex: tile.colorHex,
        cityId,
      },
      create: {
        tileIndex: tile.tileIndex,
        side: tile.side,
        positionOnSide: tile.positionOnSide,
        isCorner: tile.isCorner,
        tileType: tile.tileType,
        label: tile.label,
        subtitle: tile.subtitle,
        colorHex: tile.colorHex,
        cityId,
      },
    });
  }

  // 3. Seed 15 Infrastructure Types
  for (const infra of INFRASTRUCTURE_CATALOG) {
    await prisma.infrastructure.upsert({
      where: { code: infra.code },
      update: infra,
      create: infra,
    });
  }

  // 4. Seed Stock Companies
  for (const stock of STOCK_COMPANIES_SEED) {
    await prisma.stockCompany.upsert({
      where: { ticker: stock.ticker },
      update: stock,
      create: stock,
    });
  }

  // 5. Seed Currency Rates
  for (const rate of CURRENCY_RATES_SEED) {
    await prisma.currencyRate.upsert({
      where: { currencyCode: rate.currencyCode },
      update: rate,
      create: rate,
    });
  }

  // 6. Seed Economic Events & Event Cards
  for (const ev of ECONOMIC_EVENTS_SEED) {
    await prisma.economicEvent.upsert({
      where: { code: ev.code },
      update: {
        title: ev.title,
        description: ev.description,
        category: ev.category,
        condition: ev.condition as any,
        effectsJson: ev.effectsJson,
        isGlobal: ev.isGlobal,
      },
      create: {
        code: ev.code,
        title: ev.title,
        description: ev.description,
        category: ev.category,
        condition: ev.condition as any,
        effectsJson: ev.effectsJson,
        isGlobal: ev.isGlobal,
      },
    });
  }

  // 7. Seed System Match Presets
  const presets = [
    {
      name: 'Standard Global Match',
      description: 'Official 30-round Business Empire rules with all financial systems enabled.',
      settings: {
        startingCash: 100000,
        maxRounds: 30,
        turnTimerSeconds: 90,
        startingBonus: 20000,
        stockMarketEnabled: true,
        currencyExchangeEnabled: true,
        globalEventsEnabled: true,
        tradingEnabled: true,
        auctionsEnabled: true,
        winningCondition: 'HIGHEST_NET_WORTH',
        bankruptcyMode: 'ELIMINATE_AND_AUCTION',
      },
    },
    {
      name: 'Rapid Blitz (15 Rounds)',
      description: 'Fast-paced 15-round game with $150,000 starting capital and 45s turns.',
      settings: {
        startingCash: 150000,
        maxRounds: 15,
        turnTimerSeconds: 45,
        startingBonus: 30000,
        stockMarketEnabled: true,
        currencyExchangeEnabled: false,
        globalEventsEnabled: true,
        tradingEnabled: true,
        auctionsEnabled: true,
        winningCondition: 'HIGHEST_NET_WORTH',
        bankruptcyMode: 'RESCUE_LOAN',
      },
    },
    {
      name: 'Target Billionaire ($2M)',
      description: 'Unlimited rounds race to reach $2,000,000 total net worth.',
      settings: {
        startingCash: 120000,
        maxRounds: 0,
        turnTimerSeconds: 90,
        startingBonus: 25000,
        stockMarketEnabled: true,
        currencyExchangeEnabled: true,
        globalEventsEnabled: true,
        tradingEnabled: true,
        auctionsEnabled: true,
        winningCondition: 'TARGET_WEALTH',
        targetWealthAmount: 2000000,
        bankruptcyMode: 'ELIMINATE_AND_AUCTION',
      },
    },
    {
      name: 'Team Corporate War (4v4)',
      description: 'High-stakes Team Battle with shared treasury and team assistance.',
      settings: {
        startingCash: 125000,
        maxRounds: 30,
        turnTimerSeconds: 90,
        startingBonus: 25000,
        teamSharedTreasury: true,
        teamAssistanceEnabled: true,
        stockMarketEnabled: true,
        currencyExchangeEnabled: true,
        globalEventsEnabled: true,
        winningCondition: 'TEAM_VICTORY',
        bankruptcyMode: 'RESTRUCTURE_AND_CONTINUE',
      },
    },
  ];

  const existingPresets = await prisma.matchPreset.findMany({ where: { isSystem: true } });
  const existingNames = new Set(existingPresets.map((p) => p.name));
  for (const preset of presets) {
    if (!existingNames.has(preset.name)) {
      await prisma.matchPreset.create({
        data: {
          name: preset.name,
          description: preset.description,
          isSystem: true,
          settings: preset.settings,
        },
      });
    }
  }

  // 8. Seed Default Admin Account
  const adminPasswordHash = await bcrypt.hash(env.adminSecretKey, 10);
  await prisma.user.upsert({
    where: { email: env.adminEmail },
    update: { role: 'ADMIN' },
    create: {
      email: env.adminEmail,
      username: 'EmpireAdmin',
      passwordHash: adminPasswordHash,
      role: 'ADMIN',
      profile: {
        create: {
          displayName: 'Empire Administrator',
          onboardingCompleted: true,
          onlineStatus: 'OFFLINE',
        },
      },
    },
  });

  console.log('Database seed complete.');
}

if (require.main === module) {
  runSeed()
    .catch((err) => {
      console.error('Seed error:', err);
      process.exit(1);
    })
    .finally(async () => {
      await prisma.$disconnect();
    });
}

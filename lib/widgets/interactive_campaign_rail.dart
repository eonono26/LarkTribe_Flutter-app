import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'link_resolver.dart';
import 'product_card.dart';

/// Admin-managed editorial promotional cards shown directly below the hero.
/// Images and destinations come from live interactive_banner campaigns.
class InteractiveCampaignRail extends StatelessWidget {
  final List<Campaign> campaigns;

  const InteractiveCampaignRail({super.key, required this.campaigns});

  @override
  Widget build(BuildContext context) {
    if (campaigns.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: SizedBox(
        height: 258,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter),
          scrollDirection: Axis.horizontal,
          itemCount: campaigns.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final campaign = campaigns[index];
            return SizedBox(
              width: 198,
              child: Material(
                color: AppColors.paper,
                child: InkWell(
                  onTap: () => openLink(context, campaign.linkUrl),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(campaign.image, fit: BoxFit.cover),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xB8000000)],
                            stops: [0.42, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 13,
                        right: 13,
                        bottom: 13,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              campaign.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.headlineSm(Colors.white).copyWith(height: 1.08),
                            ),
                            if (campaign.description.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                campaign.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.bodySm(Colors.white.withOpacity(.9)),
                              ),
                            ],
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                Text(campaign.ctaLabel.toUpperCase(), style: AppType.labelBadge(Colors.white)),
                                const SizedBox(width: 7),
                                const Icon(Icons.arrow_forward, size: 14, color: Colors.white),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

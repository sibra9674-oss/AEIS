import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Part = {
  id: string;
  name: string;
  share: number;
  isBlood: boolean;
  amount: number;
  removed: boolean;
};

type BeakerReagent = { name: string; volume: number; color: string };

type Data = {
  working: boolean;
  hasCorpse: boolean;
  corpseName?: string;
  priceMult?: number;
  parts?: Part[];
  beaker: {
    name: string;
    volume: number;
    max: number;
    contents: BeakerReagent[];
  } | null;
};

export const XenoCutter = () => {
  const { act, data } = useBackend<Data>();
  const { working, hasCorpse, corpseName, priceMult = 1, parts = [], beaker } =
    data;

  return (
    <Window width={460} height={560} theme="xeno">
      <Window.Content scrollable>
        <Stack vertical fill>
          <Stack.Item>
            <Section
              title="Specimen"
              buttons={
                <Button
                  icon="eject"
                  disabled={!hasCorpse || working}
                  onClick={() => act('eject_corpse')}
                >
                  Eject
                </Button>
              }
            >
              {hasCorpse ? (
                <LabeledList>
                  <LabeledList.Item label="Subject">
                    {corpseName}
                  </LabeledList.Item>
                  <LabeledList.Item label="Requisitions pay">
                    <ProgressBar
                      value={priceMult}
                      minValue={0}
                      maxValue={1}
                      ranges={{
                        good: [0.7, 1],
                        average: [0.4, 0.7],
                        bad: [0, 0.4],
                      }}
                    >
                      {Math.round(priceMult * 100)}% of the full price
                    </ProgressBar>
                  </LabeledList.Item>
                </LabeledList>
              ) : (
                <NoticeBox>
                  Drag a probed xenomorph corpse onto the machine.
                </NoticeBox>
              )}
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section title="Parts">
              {!hasCorpse && <Box color="label">No specimen loaded.</Box>}
              {hasCorpse && !parts.length && (
                <Box color="label">Nothing to cut.</Box>
              )}
              {parts.map((part) => (
                <Stack key={part.id} align="center" mb={1}>
                  <Stack.Item grow>
                    <Box bold color={part.removed ? 'grey' : undefined}>
                      {part.name[0].toUpperCase() + part.name.slice(1)}
                    </Box>
                    <Box color="label">
                      {part.isBlood
                        ? `${part.amount} units into the beaker`
                        : 'Cut out, then extract'}
                      {' | '}-{Math.round(part.share * 100)}% price
                    </Box>
                  </Stack.Item>
                  <Stack.Item>
                    <Button
                      icon={part.isBlood ? 'tint' : 'cut'}
                      color={part.isBlood ? 'green' : 'bad'}
                      disabled={part.removed || working || (part.isBlood && !beaker)}
                      onClick={() => act('cut', { id: part.id })}
                    >
                      {part.removed
                        ? 'Removed'
                        : part.isBlood
                          ? 'Drain'
                          : 'Cut out'}
                    </Button>
                  </Stack.Item>
                </Stack>
              ))}
              {working && <NoticeBox info>Working...</NoticeBox>}
            </Section>
          </Stack.Item>
          <Stack.Item>
            <Section
              title="Beaker"
              buttons={
                <Button
                  icon="eject"
                  disabled={!beaker || working}
                  onClick={() => act('eject_beaker')}
                >
                  Eject
                </Button>
              }
            >
              {beaker ? (
                <>
                  <ProgressBar value={beaker.volume} minValue={0} maxValue={beaker.max}>
                    {beaker.volume}/{beaker.max} units
                  </ProgressBar>
                  <LabeledList mt={1}>
                    {beaker.contents.map((reagent) => (
                      <LabeledList.Item
                        key={reagent.name}
                        label={reagent.name}
                        color={reagent.color}
                      >
                        {reagent.volume} units
                      </LabeledList.Item>
                    ))}
                  </LabeledList>
                </>
              ) : (
                <Box color="label">Insert a beaker to drain blood.</Box>
              )}
            </Section>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

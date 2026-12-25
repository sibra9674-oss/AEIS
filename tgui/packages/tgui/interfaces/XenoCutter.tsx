import { Box, Button, Icon, ProgressBar, Stack } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Part = {
  id: string;
  name: string;
  share: number;
  isBlood: boolean;
  amount: number;
  removed: boolean;
  reagent: string;
  reagentColor: string;
};

type BeakerReagent = { name: string; volume: number; color: string };

type Data = {
  working: boolean;
  cuttingName: string;
  progress: number;
  hasCorpse: boolean;
  corpseName?: string;
  corpseTier?: number;
  priceMult?: number;
  parts?: Part[];
  beaker: {
    name: string;
    volume: number;
    max: number;
    contents: BeakerReagent[];
  } | null;
};

const PART_ICONS: Record<string, string> = {
  blood: 'tint',
  neural: 'brain',
  jelly: 'prescription-bottle',
  acid: 'flask',
};

const card = {
  background: 'rgba(8, 14, 10, 0.72)',
  border: '1px solid rgba(120, 200, 90, 0.28)',
  borderRadius: '4px',
  padding: '8px 10px',
} as const;

const Caption = (props: { children: React.ReactNode }) => (
  <Box
    style={{
      fontSize: '10px',
      letterSpacing: '2px',
      textTransform: 'uppercase',
      color: '#7bc043',
      marginBottom: '6px',
    }}
  >
    {props.children}
  </Box>
);

const PartCard = (props: { part: Part; disabled: boolean }) => {
  const { act } = useBackend<Data>();
  const { part, disabled } = props;
  return (
    <Box
      style={{
        ...card,
        opacity: part.removed ? 0.45 : 1,
        borderColor: part.removed
          ? 'rgba(255,255,255,0.1)'
          : 'rgba(120, 200, 90, 0.45)',
      }}
    >
      <Stack align="center">
        <Stack.Item>
          <Box
            style={{
              width: '38px',
              height: '38px',
              borderRadius: '50%',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              background: 'rgba(123, 192, 67, 0.15)',
              border: `2px solid ${part.reagentColor}`,
            }}
          >
            <Icon
              name={part.removed ? 'check' : PART_ICONS[part.id] || 'bone'}
              size={1.3}
              color={part.removed ? 'grey' : part.reagentColor}
            />
          </Box>
        </Stack.Item>
        <Stack.Item grow>
          <Box bold style={{ textTransform: 'capitalize' }}>
            {part.name}
          </Box>
          <Box color="label" fontSize="11px">
            <Icon name="circle" color={part.reagentColor} size={0.6} />{' '}
            {part.amount}u {part.reagent}
          </Box>
          <Box color="bad" fontSize="11px">
            -{Math.round(part.share * 100)}% price
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Button
            width="92px"
            textAlign="center"
            icon={part.isBlood ? 'tint' : 'cut'}
            color={part.isBlood ? 'green' : 'bad'}
            disabled={part.removed || disabled}
            onClick={() => act('cut', { id: part.id })}
          >
            {part.removed ? 'Removed' : part.isBlood ? 'Drain' : 'Cut out'}
          </Button>
        </Stack.Item>
      </Stack>
    </Box>
  );
};

export const XenoCutter = () => {
  const { act, data } = useBackend<Data>();
  const {
    working,
    cuttingName,
    progress,
    hasCorpse,
    corpseName,
    corpseTier,
    priceMult = 1,
    parts = [],
    beaker,
  } = data;

  const priceColor =
    priceMult > 0.7 ? '#7bc043' : priceMult > 0.4 ? '#e0a020' : '#d6402e';

  return (
    <Window width={470} height={640} theme="xeno">
      <Window.Content scrollable>
        <Stack vertical>
          <Stack.Item>
            <Box style={card}>
              <Caption>Specimen</Caption>
              {hasCorpse ? (
                <>
                  <Stack align="center">
                    <Stack.Item grow>
                      <Box bold fontSize="16px">
                        {corpseName}
                      </Box>
                      <Box color="label">Tier {corpseTier}</Box>
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="eject"
                        disabled={working}
                        onClick={() => act('eject_corpse')}
                      >
                        Eject
                      </Button>
                    </Stack.Item>
                  </Stack>
                  <Box mt={1} color="label" fontSize="11px">
                    REQUISITIONS PAY
                  </Box>
                  <ProgressBar value={priceMult} minValue={0} maxValue={1} color={priceColor}>
                    {Math.round(priceMult * 100)}% of the full price
                  </ProgressBar>
                </>
              ) : (
                <Box textAlign="center" py={3} color="label">
                  <Icon name="skull-crossbones" size={2} />
                  <Box mt={1}>
                    Drag a probed xenomorph corpse onto the machine.
                  </Box>
                </Box>
              )}
            </Box>
          </Stack.Item>
          {working && (
            <Stack.Item>
              <Box style={card}>
                <Caption>Cutting: {cuttingName}</Caption>
                <ProgressBar value={progress} minValue={0} maxValue={1} color="orange" />
              </Box>
            </Stack.Item>
          )}
          <Stack.Item>
            <Caption>Parts</Caption>
            <Stack vertical>
              {!hasCorpse && (
                <Box color="label" textAlign="center">
                  No specimen loaded.
                </Box>
              )}
              {parts.map((part) => (
                <Stack.Item key={part.id}>
                  <PartCard
                    part={part}
                    disabled={working || (part.isBlood && !beaker)}
                  />
                </Stack.Item>
              ))}
            </Stack>
          </Stack.Item>
          <Stack.Item>
            <Box style={card}>
              <Stack align="center">
                <Stack.Item grow>
                  <Caption>Beaker</Caption>
                </Stack.Item>
                <Stack.Item>
                  <Button
                    icon="eject"
                    disabled={!beaker || working}
                    onClick={() => act('eject_beaker')}
                  >
                    Eject
                  </Button>
                </Stack.Item>
              </Stack>
              {beaker ? (
                <>
                  <Box
                    style={{
                      display: 'flex',
                      height: '16px',
                      borderRadius: '3px',
                      overflow: 'hidden',
                      background: 'rgba(255,255,255,0.08)',
                    }}
                  >
                    {beaker.contents.map((reagent) => (
                      <Box
                        key={reagent.name}
                        style={{
                          width: `${(reagent.volume / beaker.max) * 100}%`,
                          background: reagent.color,
                        }}
                      />
                    ))}
                  </Box>
                  <Box mt={1} color="label" fontSize="11px">
                    {beaker.name}: {Math.round(beaker.volume)}/{beaker.max} units
                  </Box>
                  {beaker.contents.map((reagent) => (
                    <Box key={reagent.name} fontSize="12px">
                      <Icon name="circle" color={reagent.color} size={0.6} />{' '}
                      {reagent.name}: {Math.round(reagent.volume)}u
                    </Box>
                  ))}
                </>
              ) : (
                <Box color="label">Insert a beaker to drain blood.</Box>
              )}
            </Box>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

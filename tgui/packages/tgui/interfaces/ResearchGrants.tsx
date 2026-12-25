import {
  Box,
  Button,
  Icon,
  ProgressBar,
  Stack,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';

type Component = {
  name: string;
  color: string;
  units: number | null;
  have: number;
  xeno: boolean;
};

type Grant = {
  tier: number;
  available: boolean;
  refreshIn?: number;
  name?: string;
  reward?: number;
  time?: number;
  hidden?: boolean;
  components?: Component[];
  unexpected?: string[];
};

type BeakerReagent = { name: string; volume: number; color: string };

type Data = {
  fulton: boolean;
  analyzing: boolean;
  progress: number;
  selected: number;
  reportState: string;
  report: string[];
  beaker: {
    name: string;
    volume: number;
    max: number;
    contents: BeakerReagent[];
  } | null;
  grants: Grant[];
};

const TIER_COLORS = ['#3fb9a6', '#4a90e2', '#a06be0', '#e0a020'];

const panel = {
  background: 'rgba(12, 18, 30, 0.8)',
  border: '1px solid rgba(255,255,255,0.1)',
  borderRadius: '4px',
  padding: '10px 12px',
} as const;

const Caption = (props: { children: React.ReactNode }) => (
  <Box
    style={{
      fontSize: '10px',
      letterSpacing: '2px',
      textTransform: 'uppercase',
      color: '#8ea2bd',
      marginBottom: '6px',
    }}
  >
    {props.children}
  </Box>
);

const fmtTime = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;

const GrantCard = (props: { grant: Grant; selected: boolean }) => {
  const { act } = useBackend<Data>();
  const { grant, selected } = props;
  const color = TIER_COLORS[(grant.tier - 1) % TIER_COLORS.length];
  if (!grant.available) {
    return (
      <Box style={{ ...panel, opacity: 0.55, borderLeft: `4px solid ${color}` }}>
        <Box bold>
          <Icon name="hourglass-half" /> Grant {grant.tier}
        </Box>
        <Box color="label" fontSize="12px">
          A new grant appears in {fmtTime(grant.refreshIn || 0)}
        </Box>
      </Box>
    );
  }
  const xenoCount = (grant.components || []).filter((c) => c.xeno).length;
  return (
    <Box
      onClick={() => act('select', { tier: grant.tier })}
      style={{
        ...panel,
        cursor: 'pointer',
        borderLeft: `4px solid ${color}`,
        background: selected ? 'rgba(40, 60, 100, 0.85)' : panel.background,
        borderColor: selected ? color : 'rgba(255,255,255,0.1)',
      }}
    >
      <Stack align="center">
        <Stack.Item grow>
          <Box style={{ fontSize: '10px', letterSpacing: '2px', color }}>
            TIER {grant.tier}
          </Box>
          <Box bold fontSize="15px">
            {grant.name}
          </Box>
          <Box color="label" fontSize="11px">
            {grant.components?.length} reagents
            {xenoCount > 0 && ` (${xenoCount} xeno)`} - {grant.time}s
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Box style={{ textAlign: 'right' }}>
            <Box bold fontSize="22px" color={color}>
              +{grant.reward}
            </Box>
            <Box color="label" fontSize="10px">
              POINTS
            </Box>
          </Box>
        </Stack.Item>
      </Stack>
    </Box>
  );
};

const Recipe = (props: { grant: Grant }) => {
  const { grant } = props;
  return (
    <Box>
      {(grant.components || []).map((c) => {
        const target = c.units;
        const done = target !== null && Math.abs(c.have - target) <= 1;
        return (
          <Box
            key={c.name}
            style={{
              padding: '6px 0',
              borderBottom: '1px solid rgba(255,255,255,0.06)',
            }}
          >
            <Stack align="center">
              <Stack.Item>
                <Icon name="circle" color={c.color} />
              </Stack.Item>
              <Stack.Item grow>
                <Box bold>
                  {c.name}
                  {c.xeno && (
                    <Box as="span" ml={1} color="#7bc043" fontSize="10px">
                      XENO
                    </Box>
                  )}
                </Box>
              </Stack.Item>
              <Stack.Item>
                <Box color={done ? 'good' : 'label'}>
                  {Math.round(c.have)}u
                  {target !== null ? ` / ${target}u` : ' / ?'}
                  {done && <Icon name="check" ml={1} />}
                </Box>
              </Stack.Item>
            </Stack>
            {target !== null && (
              <ProgressBar
                mt={0.5}
                value={Math.min(c.have, target * 1.5)}
                minValue={0}
                maxValue={target * 1.5}
                color={done ? 'good' : 'average'}
              />
            )}
          </Box>
        );
      })}
      {grant.hidden && (
        <Box mt={1} color="label" fontSize="11px">
          Proportions are unknown. Try a mixture and read the report.
        </Box>
      )}
      {!!grant.unexpected?.length && (
        <Box mt={1} color="bad" fontSize="12px">
          <Icon name="exclamation-triangle" /> Not part of this grant:{' '}
          {grant.unexpected.join(', ')}
        </Box>
      )}
    </Box>
  );
};

export const ResearchGrants = () => {
  const { act, data } = useBackend<Data>();
  const { fulton, analyzing, progress, selected, reportState, report, beaker, grants } =
    data;
  const grant = grants.find((g) => g.tier === selected && g.available);

  return (
    <Window width={780} height={640} theme="ntos">
      <Window.Content scrollable>
        <Stack vertical fill>
          <Stack.Item>
            <Box
              style={{
                ...panel,
                borderColor: fulton ? '#e0a020' : 'rgba(255,255,255,0.1)',
              }}
            >
              <Stack align="center">
                <Stack.Item grow>
                  <Box bold>
                    <Icon name="parachute-box" /> Fulton capture:{' '}
                    <Box as="span" color={fulton ? '#e0a020' : 'label'}>
                      {fulton ? 'ON' : 'OFF'}
                    </Box>
                  </Box>
                  <Box color="label" fontSize="11px">
                    {fulton
                      ? 'Alien corpses are delivered here. Requisitions get no points for them.'
                      : 'Alien corpses are sold to requisitions.'}
                  </Box>
                </Stack.Item>
                <Stack.Item>
                  <Button
                    color={fulton ? 'average' : 'default'}
                    icon="power-off"
                    onClick={() => act('toggle_fulton')}
                  >
                    Switch
                  </Button>
                </Stack.Item>
              </Stack>
            </Box>
          </Stack.Item>
          <Stack.Item grow>
            <Stack fill>
              <Stack.Item basis="38%">
                <Caption>Available grants</Caption>
                <Stack vertical>
                  {grants.map((g) => (
                    <Stack.Item key={g.tier}>
                      <GrantCard grant={g} selected={g.tier === selected} />
                    </Stack.Item>
                  ))}
                </Stack>
              </Stack.Item>
              <Stack.Item grow>
                <Stack vertical>
                  <Stack.Item>
                    <Box style={panel}>
                      <Caption>Recipe</Caption>
                      {grant ? (
                        <>
                          <Box bold fontSize="16px">
                            {grant.name}
                          </Box>
                          <Recipe grant={grant} />
                        </>
                      ) : (
                        <Box color="label">Select an available grant.</Box>
                      )}
                    </Box>
                  </Stack.Item>
                  <Stack.Item>
                    <Box style={panel}>
                      <Stack align="center">
                        <Stack.Item grow>
                          <Caption>Beaker</Caption>
                        </Stack.Item>
                        <Stack.Item>
                          <Button
                            icon="eject"
                            disabled={!beaker || analyzing}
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
                              height: '14px',
                              borderRadius: '3px',
                              overflow: 'hidden',
                              background: 'rgba(255,255,255,0.08)',
                            }}
                          >
                            {beaker.contents.map((r) => (
                              <Box
                                key={r.name}
                                style={{
                                  width: `${(r.volume / beaker.max) * 100}%`,
                                  background: r.color,
                                }}
                              />
                            ))}
                          </Box>
                          <Box mt={1} color="label" fontSize="11px">
                            {beaker.name}: {Math.round(beaker.volume)}/{beaker.max} units
                          </Box>
                        </>
                      ) : (
                        <Box color="label">Insert a beaker with the mixture.</Box>
                      )}
                    </Box>
                  </Stack.Item>
                  <Stack.Item>
                    <Button
                      fluid
                      textAlign="center"
                      fontSize="15px"
                      icon="flask"
                      color="good"
                      disabled={!grant || !beaker || analyzing}
                      onClick={() => act('analyze')}
                    >
                      {analyzing ? 'Analysing...' : 'Analyse the mixture'}
                    </Button>
                    {analyzing && (
                      <ProgressBar mt={1} value={progress} minValue={0} maxValue={1} color="good" />
                    )}
                  </Stack.Item>
                  {!!report?.length && !analyzing && (
                    <Stack.Item>
                      <Box
                        style={{
                          ...panel,
                          borderColor:
                            reportState === 'ok' ? '#4fd68a' : '#d6402e',
                        }}
                      >
                        <Caption>Last report</Caption>
                        {report.map((line) => (
                          <Box key={line} color={reportState === 'ok' ? 'good' : 'bad'}>
                            {line}
                          </Box>
                        ))}
                      </Box>
                    </Stack.Item>
                  )}
                </Stack>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};

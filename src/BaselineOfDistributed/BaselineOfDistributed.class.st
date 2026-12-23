"
I load Distributed, which needs nothing else than Pharo.

	Metacello new
		githubUser: 'Gabriel-Darbord' project: 'pharo-distributed' commitish: 'main' path: 'src';
		baseline: 'Distributed';
		load

The group 'default' is the library alone. 'tests' adds its tests, 'benchmarks' the measures, and 'all' is everything.
"
Class {
	#name : 'BaselineOfDistributed',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfDistributed',
	#package : 'BaselineOfDistributed'
}

{ #category : 'baselines' }
BaselineOfDistributed >> baseline: spec [

	<baseline>
	spec for: #common do: [
			spec
				package: 'Distributed';
				package: 'Distributed-Benchmarks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Checks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Tests' with: [ spec requires: #( 'Distributed' ) ].
			spec
				group: 'default' with: #( 'Distributed' );
				group: 'tests' with: #( 'Distributed-Tests' );
				group: 'benchmarks' with: #( 'Distributed-Benchmarks' );
				group: 'checks' with: #( 'Distributed-Checks' );
				group: 'all' with: #( 'default' 'tests' 'benchmarks' 'checks' ) ]
]

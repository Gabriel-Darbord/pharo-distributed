"
I load Distributed, which needs nothing else than Pharo.

	Metacello new
		githubUser: 'Gabriel-Darbord' project: 'pharo-distributed' commitish: 'main' path: 'src';
		baseline: 'Distributed';
		load

The group 'default' is the library alone. 'tests' adds its tests, 'benchmarks' the measures, and 'all' is everything that needs only Pharo. 'interleavings' adds tests that need the project pharo-interleavings, and loads it.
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
				baseline: 'Interleavings'
				with: [ spec repository: 'github://Gabriel-Darbord/pharo-interleavings:4b728c86eb124b84fe5cebdc46580677f0b13482/src' ].
			spec
				package: 'Distributed';
				package: 'Distributed-Hadoop' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Benchmarks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Checks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Tests' with: [ spec requires: #( 'Distributed' 'Distributed-Checks' ) ];
				package: 'Distributed-Hadoop-Tests' with: [ spec requires: #( 'Distributed-Hadoop' ) ];
				package: 'Distributed-Interleavings-Tests' with: [ spec requires: #( 'Distributed-Tests' 'Interleavings' ) ].
			spec
				group: 'default' with: #( 'Distributed' 'Distributed-Hadoop' );
				group: 'tests' with: #( 'Distributed-Tests' 'Distributed-Hadoop-Tests' );
				group: 'benchmarks' with: #( 'Distributed-Benchmarks' );
				group: 'checks' with: #( 'Distributed-Checks' );
				group: 'interleavings' with: #( 'Distributed-Interleavings-Tests' );
				group: 'all' with: #( 'default' 'tests' 'benchmarks' 'checks' ) ].
	spec for: #'pharo13.x' do: [
			spec
				package: 'Distributed-Pharo13' with: [ spec requires: #( 'Distributed' ) ];
				group: 'default' with: #( 'Distributed-Pharo13' ) ]
]

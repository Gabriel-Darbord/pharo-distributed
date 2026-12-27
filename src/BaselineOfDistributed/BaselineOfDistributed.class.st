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
			spec baseline: 'HTTP2' with: [
					spec
						repository: 'github://Gabriel-Darbord/pharo-http2:a4e9ac640ebf2675853a4cf47cb4bc3990dea97f/src';
						loads: #( 'TLS' ) ].
			spec
				package: 'Distributed' with: [ spec requires: #( 'HTTP2' ) ];
				package: 'Distributed-Hadoop' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Benchmarks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Checks' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Tests' with: [ spec requires: #( 'Distributed' ) ];
				package: 'Distributed-Hadoop-Tests' with: [ spec requires: #( 'Distributed-Hadoop' ) ].
			spec
				group: 'default' with: #( 'Distributed' 'Distributed-Hadoop' );
				group: 'tests' with: #( 'Distributed-Tests' 'Distributed-Hadoop-Tests' );
				group: 'benchmarks' with: #( 'Distributed-Benchmarks' );
				group: 'checks' with: #( 'Distributed-Checks' );
				group: 'all' with: #( 'default' 'tests' 'benchmarks' 'checks' ) ].
	spec for: #'pharo13.x' do: [
			spec
				package: 'Distributed-Pharo13' with: [ spec requires: #( 'Distributed' ) ];
				group: 'default' with: #( 'Distributed-Pharo13' ) ]
]
